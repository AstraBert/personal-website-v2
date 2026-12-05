---
publishDate: 2026-12-02T00:00:00Z
author: Clelia Astra Bertelli
title: Programming a Programming Language - Part 1
excerpt: Yapping about the first step I took in developing my own programming language (for learning purposes)
category: Coding
tags:
  - programming-languages
  - learning
  - coding
metadata:
  canonical: https://clelia.dev/blog/2026-12-02-programming-a-programming-language-part-1
---

Programming language design and development have always fascinated me.

It blows my mind every time I think about how we manage to turn an arbitrarily complex set of rules and syntax into instructions a machine can use.
But, for most software people (myself included), languages are like software for most non-software people: we know how to use them, we appreciate their complexity and discuss their features, but we rarely know what's going on under the hood.

So I set a goal for myself: learn more about language design and development by building my own toy programming language.

Yes, I said _toy_ programming language: it is not intended for anyone to use (not even myself); it's just a learning exercise. I acknowledge that usability is a big part of a language, and it _will_ be part of my learning journey, but the final result (if I ever reach it) still won't be meant for adoption.

To understand the extent to which you shouldn't use this language, let's start with the name: ToyLang.

## The First Choice

The first choice I had to make when starting to write ToyLang was, of course, in which language to develop it.

The obvious choice for me would've been Rust: low-level, high-performance. But I wanted to set myself a challenge within the challenge, so I decided to go with a language that I didn't know: [Gleam](https://gleam.run).

Gleam is a statically typed, functional programming language that belongs to the Erlang "family": it runs on the [BEAM](https://en.wikipedia.org/wiki/BEAM_(Erlang_virtual_machine)) (the Erlang virtual machine), compiles to Erlang and JS, interoperates with other BEAM-based languages like Elixir, and supports a foreign function interface (FFI) for JavaScript.

Beyond all these nice features, what sold me were two things:

- Gleam promises to be friendly and, unlike many other languages, it _really_ is. Its syntax is very similar to Rust (but it's garbage collected), and I picked it up in an afternoon (and, from what I heard and read online, many other people did too).
- Also unlike other non-mainstream languages I tried, Gleam is the first one whose LSP in Zed works seamlessly and offers all the functionality I get from rust-analyzer or GoLSP. Since I'm writing Gleam by hand to learn it, this is _the_ most important item on the list: if Gleam had bad IDE support, I would've abandoned it immediately.

I'm also very aligned with the Gleam community's values:

![Gleam community values](/static/images/gleam_community_values.png)

When I'm unsure about how things are done in Gleam, I use [the official language overview](https://tour.gleam.run/everything/), which has everything you need to get started and more.

Overall, I'm very happy and excited about Gleam. It has quickly become my second favorite programming language, tied with Go and behind Rust.


## Using AI to Learn

I'm not a language development expert, so I wouldn't know where to start or what to do.

That's where I've found AI to be most useful recently: I brainstorm a plan with Claude, and the result is an implementation document with the project specification, requirements, steps to complete the project, and milestones for each step. Inside each step, the model also provides pseudocode to guide me through tricky implementations (or when I request it because I'm unsure how to do something). I use the pseudocode as a blueprint, but I make sure to implement everything by hand and understand each step. If I don't understand something, I ask the model to expand on it or break a step into two smaller steps so I can really get a grasp of what I'm doing.

At a time when LLMs are producing overwhelming quantities of text, images, and code, I've found that asking AI for the minimum amount of information I need to get things done reduces the cognitive burden and boosts my confidence. It also avoids making me feel stupid or useless, as I often do when I let AI do everything for me and get lost in seas of text and code.

I feel like this approach is really empowering: I'm enjoying coding and, at the same time, learning by doing things that a few months ago I would've only dreamed of. I believe this should be the future of software development: pair programming, brainstorming, improving, and learning with AI, rather than letting it do everything for me. I understand this might not be the same for everyone or in every situation, but I will definitely continue and ramp up on this track to learn and grow as much as I can, while still using my judgement and critical thinking when planning and writing code.

## The Language Syntax, For Now

ToyLang, as of version 0.1.1 (the latest one at the time of writing), only works with numbers (64-bit signed integers and double-precision floats). It supports variable bindings with `let` (they cannot be re-defined or mutated), function definitions with `fn` (functions are just a special kind of variables), and, of course, arithmetic operations between numbers and variables.

It doesn't support control flow, loops, or conditional statements, but some of these features are in the works for v0.2.

Here's an example of a ToyLang program:

```toy
let double = fn[x: Float]{ x * 2 }
let x = double[double[2]] # 8
let half = fn[x: Float]{ x / 2 }
let y = half[half[8]] # 2
x + y # prints 10.0
```

Lines that are not comments or variable bindings/function definitions are printed to standard output.

You can find a fuller syntax reference in the [language playground](https://astrabert.github.io/toylang/). Since the language is written in Gleam, its interpreter can be transpiled to JS and used directly in the browser.

In this blog post, I'll give you a higher-level overview of how the language pipeline works. In the next parts of this series, we'll focus more on the engineering side.

## The Common Path: Lexer, Parser and Checker

### The Lexer

The first piece of the pipeline is the lexer, which takes raw strings and matches them to language tokens. Tokens are higher-level representations of these raw strings. The lexer has no context for what each token does or how tokens combine; it just knows that `let ` matches a `Let` token and `[` matches an `LSquare` token, and so on. The lexer works greedily: it ignores whitespace, tabs, and `\r` (why Windows? Why?) and tries to find the longest stretch of characters that can be represented as a token. This works for variable names and numbers, using a very simple heuristic for floats and integers: does it have a `.` followed by digits? If so, it's a `Float`; otherwise, it's an `Int`.

Of course, the lexer has its own rules to catch invalid patterns early. For example, `5.` (with no digits after the decimal point) is an invalid token: you can write `5` (an integer) or `5.0` (a float), but there is no shorthand form. The lexer also checks that variable names are valid: they must start with a Latin alphabet letter or an underscore, and contain only Latin alphabet letters, underscores, and numbers. (`_hello1` and `hello_1` are valid names; `1_hello` and `dollar$` are not.) The lexer can't catch every error, though. It translates `let let = 1` as `[Let, Let, Eq, IntNum(1), EOF]`, since it has no concept of `let` being both a variable declaration keyword and a variable name. Catching that is the parser's job.

Here is the full list of tokens, if you're curious:

```gleam
/// Token kind for ToyLang.
pub type TokenKind {
  /// `let` keyword for immutable
  /// variable assignment
  Let
  /// Identifier for a variable
  Ident(String)
  /// = (assignment operator)
  Eq
  /// integer
  IntNum(Int)
  /// float
  FloatNum(Float)
  /// + (sum)
  Plus
  /// - (subtraction and negative numbers)
  Minus
  /// * (for multiplications)
  Star
  /// / (for float divisions)
  Slash
  /// % (modulo)
  Percent
  /// ** (power)
  StarStar
  /// // (floor division)
  SlashSlash
  /// )
  RParen
  /// (
  LParen
  /// \\n
  Newline
  /// End of input
  EOF
  /// Function definition token
  Fn
  /// Comma for function parameters
  Comma
  /// Left curly bracket (start of function body definition, `{`)
  LBrace
  /// Right curly bracket (end of function body definition, `}`)
  RBrace
  /// Colon, for type annotations
  Colon
  /// Left square bracket (opens function params definition and function calls, `[`)
  LSquare
  /// Right square bracket (closes function params definition and function calls, `]`)
  RSquare
}
```

You can also find the lexer's source code [here](https://github.com/AstraBert/toylang/blob/main/src/toylang/lexer.gleam).

### The Parser

The parser takes tokens produced by the lexer and turns them into statements and expressions. To give you a sense of the difference between a statement and an expression, here's the code:

```gleam
/// Supported binary operation
/// for ToyLang
pub type BinaryOp {
  Add
  Sub
  Mul
  Div
  FloorDiv
  Pow
  Mod
}

pub type TypeAnnotation {
  IntAnn
  FloatAnn
}

pub type FunctionParam {
  FunctionParam(name: String, annotation: TypeAnnotation)
}

pub type FunctionBody {
  FunctionBody(lets: List(Stmt), final: Expr)
}

pub type Expr {
  /// Integer Literal
  IntLit(Int)
  /// Float Literal
  FloatLit(Float)
  /// Negated expression (uses unary '-')
  Neg(Expr)
  /// Binary operation (operator, left expression, right expression)
  BinOp(BinaryOp, Expr, Expr)
  /// Variable (name, line, col)
  Var(String, Int, Int)
  /// Function call (name, arguments, line, col)
  Call(String, List(Expr), Int, Int)
}

pub type Stmt {
  /// An expression statement
  ExprStmt(Expr)
  /// A variable assignment statement (name, expression, line, column)
  Let(String, Expr, Int, Int)
  /// A function declaration statement (name, parameters, body, line, column)
  FuncDef(String, List(FunctionParam), FunctionBody, Int, Int)
}
```

As you can see, an expression boils down to whatever can be evaluated to the 'atomic' unit of ToyLang: a number (a `Float` or `Int`, it doesn't matter). This includes number literals (like `5` or `10.0`), arithmetic expressions (`BinOp`, like `(3 + 2) * 5.4`), negative numbers (because `-` acts as a _unary_ operator here), variables, and function calls. A statement (the unit on which ToyLang's Abstract Syntax Tree is built) is a superset of an expression: it can be an expression, a function definition, or a variable binding. Function definitions and variable bindings cannot be evaluated to numbers directly; they have to be _used_ in an expression.

The parser works top-down: it starts at the statement level and descends through one function per grammar rule, while the tree itself is assembled from the leaves up. A statement is either a `let` statement (a variable binding, or a function definition when the right-hand side starts with `fn`) or an expression statement (`ExprStmt`). Expressions are parsed through a ladder of functions, loosest first: addition and subtraction, then multiplication, division, floor division, and modulo (at one level), then negation, then power (which binds tightest), and finally the atoms (number literals, variables, calls such as `f[x]`, and parenthesised expressions). Calls and parentheses go back to the top of the ladder to parse their contents. A looser operator can only take operands that tighter levels have already built, which is why tighter operators end up deeper in the tree.

Let's take a look at a small AST example for this ToyLang program:

```toy
let x = 5
let area = fn[w: Int, h: Float] {
    let a = w * h
    a
}
-2 ** 2 + area[x, 2] # -2 ** 2 reads as -(2 ** 2), since power takes precendece over negation
```

The parser turns it into:

```ast
Program
├── Let "x"
│   └── IntLit 5
├── FuncDef "area"   (params: w: Int, h: Float)
│   ├── Let "a"
│   │   └── BinOp Mul
│   │       ├── Var "w"
│   │       └── Var "h"
│   └── result: Var "a"
└── ExprStmt
    └── BinOp Add
        ├── Neg
        │   └── BinOp Pow
        │       ├── IntLit 2
        │       └── IntLit 2
        └── Call "area"
            ├── Var "x"
            └── IntLit 2
```

I'll dedicate a proper deep dive to the lexer and parser in a future part of this blog series, when I feel more confident in the implementation and theory behind them (I'm still learning and studying).

### The Checker

The checker is not required by every language. As a matter of fact, ToyLang v0.0.0 did not have one, mostly because it only supported arithmetic and numbers, with no variables or functions.

Still, many languages like Rust or Gleam have checking rules that are separate from lexing and parsing and might only affect runtime under particular circumstances, like their type-checking systems. The checker in ToyLang does very little compared to full-blown type checkers or Rust's borrow checker, but it is still crucial for preventing invalid instructions from being run or compiled.

The checker makes sure that variables and functions are not bound twice (as I mentioned, variables are immutable and cannot be redefined with a later `let`) and that functions don't have duplicate parameters (as in `let f = fn[a: Int, a: Float]`). It also makes sure that function calls use the correct number of arguments (inspired by Gleam, we call this _arity_) and that parameters requiring `Int` values are not given `Float` ones (baby-type-checking, if you want).

The checker also makes sure that only functions are used in calls (`let x = 5` followed by `x[1]` is invalid) and that functions are only used in calls (`let f = fn[] { 1 }` followed by `let g = f`, or `f` as a final return of the program, is invalid). Finally, it makes sure that a function does not call itself. Recursion is coming in `v0.2`, but since ToyLang doesn't have conditionals yet, there would be no way to stop the recursion. Here is the checker error type:

```gleam
pub type CheckerError {
  /// a name (function or variable) is already defined
  AlreadyDefined(String, Int, Int)
  /// attempting to use a variable or function 
  /// that does not exist
  UnboundVariable(String, Int, Int)
  /// attempting to use a function without
  /// calling it
  IsAFunction(String, Int, Int)
  /// attempting to use a variable
  /// as a function
  IsAVariable(String, Int, Int)
  /// incorrect number of arguments 
  /// in a function call
  IncorrectArity(String, Int, Int)
  /// a Float is being used for an argument
  /// that requires an Int
  IncorrectArgType(String, Int, Int)
  /// function parameters don't have unique
  /// names
  ConflictingParamName(String, Int, Int)
}
```

Inspired by Rust and Gleam, I am trying to make the checker (and, in general, the entire pipeline) friendly: errors report the line and column where they occur, and explain the error as clearly as possible. My goal would be for someone unfamiliar with ToyLang's syntax or rules to pick them up in a couple of hours of trial and error with the help of the language pipeline.

## The Interpreter and the Compiler

I chose to make ToyLang both interpreted and compiled, although compilation will probably win in the long run, since I feel like I will need to focus my efforts on one of the two systems sooner or later.

Both the interpreter and the compiler run after the checker, so (at least in theory) they are dealing with an already validated abstract syntax tree.

### The Interpreter

The interpreter deals with each statement in one of two ways:

- If it is a function definition or a variable binding, it records it in the appropriate environment (for variable bindings, it evaluates the expression they are bound to before insertion; see below):

```gleam
pub type Env =
  dict.Dict(String, RunValue)

pub type Functions =
  dict.Dict(String, #(List(parser.FunctionParam), parser.FunctionBody))
```

- If it is an expression, it evaluates to a runtime value (`RunValue`, either an integer or a float). Variables are looked up in the `Env` dictionary, while arithmetic expressions are resolved one (unary or binary) operation at a time, starting from the top of the tree and recursing until we reach a leaf. The value is then propagated back through the original expression. Function calls are a bit more complicated: we first evaluate the argument expressions, then convert their types where needed (only `Int -> Float`), and finally use the parameter names and values to create a local `Env` inside the function block. We evaluate each statement in the block until we reach the final result of the call.

Take this example from above:

```ast
Program
├── Let "x"
│   └── IntLit 5
├── FuncDef "area"   (params: w: Int, h: Float)
│   ├── Let "a"
│   │   └── BinOp Mul
│   │       ├── Var "w"
│   │       └── Var "h"
│   └── result: Var "a"
└── ExprStmt
    └── BinOp Add
        ├── Neg
        │   └── BinOp Pow
        │       ├── IntLit 2
        │       └── IntLit 2
        └── Call "area"
            ├── Var "x"
            └── IntLit 2
```

The interpreter processes this as follows:

1. `Let` statement: evaluate the expression bound to it (it's an integer literal, so it gets `IntValue(5)` as `RunValue`), then insert into `Env` (`Env` is now: `{"x": IntValue(5)}`)
2. `FuncDef` statement: insert the function name, body and parameters into `Functions`, which becomes: 
    ```
    {
      "area": #([
          FunctionParam(name: "w", annotation: IntAnn), 
          FunctionParam(name: "h", annotation: FloatAnn)
        ], 
        FunctionBody(
          lets: [Let("a", BinOp(Mult, Var("w"), Var("h")))],
          final: Var("a") // final is the return expression
        )
      )
    }
    ```
3. Expression statement: evaluate `BinOp(Add, left, right)` -> evaluate `left` -> evaluate `right` -> apply `Add` to `left` and `right` -> assign the resulting `RunValue` to the original expression
4. Specifically, since `right` is a function call, we evaluate its arguments (`x -> Env[x] -> IntValue(5)` and `IntValue(2)`), convert arguments if needed (since the function's second parameter is a `Float`, we cast `IntValue(2)` to `FloatValue(2)`), and assign them to the local `Env` for the function block (`{"w": IntValue(5), "h": FloatValue(2)}`). Then we evaluate each statement in the function body and its final expression to get the result (`let a = 5 * 2.0 -> 10.0`, then `a` returns `10.0`).

Interpreting a program returns a list of `RunValue`, which gets printed in the order it was returned.

To run ToyLang in interpreted mode, use:

```bash
toylang run file.toy
```

### The Compiler

The compiler deserves a deep dive of its own, but it essentially follows the same order of evaluation as the interpreter. It doesn't evaluate to `RunValue`s; instead, it produces the intermediate representation for the [QBE](https://c9x.me/compile/) compiler backend.

This representation uses both the primitives that QBE IR exposes (temp bindings, type conversions, sums, and multiplications) and custom functions (division, floor division, power, and printing results to standard output) defined in a small Rust runtime that compiles to a static library. Here is an example of one of the functions:

```rust
#[unsafe(no_mangle)]
pub extern "C" fn tl_pow_float(i: f64, m: f64) -> f64 {
    if m < 0.0 && i == 0.0 {
        eprintln!("error: Use of negative exponent with base 0");
        std::process::exit(1);
    }

    i.powf(m)
}
```

This allows the function to be called from C-family languages using C calling conventions (`extern "C"`) and disables mangling (`#[unsafe(no_mangle)]`). Mangling is how the Rust compiler produces unique symbols for functions by encoding details such as module paths, types, or generics. The combined effect is that we can call the `tl_pow_float` function by its predictable name, passing arguments and reading results "C-style". This lets us link these functions from the Rust-compiled `libruntime.a` static library into the compiled ToyLang binary.

Here is an example of IR for this ToyLang program:

```toy
let double = fn[n: Int] { n * 2 }
double[21]
```

The compiler turns it into:

```ssa
function l $f_double(l %p_n) {
@start
    %t1 =l copy 2
    %t2 =l mul %p_n, %t1
    ret %t2
}

export function w $main() {
@start
    %t1 =l copy 21
    %t2 =l call $f_double(l %t1)
    call $tl_print_int(l %t2)
    ret 0
}
```

After the ToyLang compiler emits QBE IR, two steps turn it into a native binary:

```bash
qbe qbe -o tmp.s tmp.ssa # tmp.ssa is the file emitted by the toylang compiler
cc -o out.toyx tmp.s /path/to/libruntime.a -lm -lpthread -ldl # the last three flags are additional libraries needed on Linux (on MacOS is only -lm)
```

So the ToyLang compiler is more of a QBE IR generator, while `qbe` and `cc` are responsible for turning that IR into a native binary. The `build` command runs these steps behind the scenes:

```bash
toylang build file.toy out.toyx
```

## Conclusion

Thanks for staying with me through this very long blog post. This one was especially long because I wanted to share the motivations, processes, and technologies behind what I'm learning and building. The next ones will be more concise and engineering-focused, I promise!

If you liked this and would like to follow along on my journey, make sure to [check out my socials](https://link.clelia.dev), where I'll be sharing more. Until next time!
