import erlmark_gleam
import gleam/io
import gleam/list
import gleam/regexp
import gleam/result
import gleam/string
import simplifile

type BlogEntryBase {
  BlogEntryBase(frontmatter: String, content: String)
}

type BlogEntryDetails {
  BlogEntryDetails(
    publish_date: String,
    author: String,
    title: String,
    category: String,
    excerpt: String,
  )
}

type BlogEntry {
  BlogEntry(details: BlogEntryDetails, content: String, name: String)
}

fn read_file(file: String) -> Result(String, simplifile.FileError) {
  use content <- result.try(simplifile.read(file))
  Ok(content)
}

fn write_file(
  file: String,
  content: String,
) -> Result(Nil, simplifile.FileError) {
  simplifile.write(file, content)
}

fn ensure_dir(path: String) -> Result(Nil, simplifile.FileError) {
  use exists <- result.try(simplifile.exists(path, False))
  case exists {
    True -> Ok(Nil)
    False -> {
      simplifile.create_directory_all(path)
    }
  }
}

fn read_dir(path: String) -> Result(List(String), simplifile.FileError) {
  use ls <- result.try(simplifile.read_directory(path))
  let stripped = path |> string.remove_suffix("/")
  let mapped = ls |> list.map(fn(x) { stripped <> "/" <> x })
  Ok(mapped)
}

fn split_on_yaml_frontmatter(
  re: regexp.Regexp,
  content: String,
) -> Result(BlogEntryBase, Nil) {
  let els = re |> regexp.split(content)
  case els {
    [] | [_] -> Error(Nil)
    [_, second, ..rest] -> {
      Ok(BlogEntryBase(frontmatter: second, content: rest |> string.join("---")))
    }
  }
}

fn get_blog_entry_details_impl(
  frontmatter_lines: List(String),
  details: BlogEntryDetails,
) -> Result(BlogEntryDetails, Nil) {
  case frontmatter_lines {
    [] -> Ok(details)
    [first, ..rest] -> {
      case first |> string.split_once(":") {
        Ok(#(prefix, content)) -> {
          case prefix {
            "publishDate" -> {
              let content = content |> string.trim
              let details =
                BlogEntryDetails(
                  publish_date: content,
                  title: details.title,
                  author: details.author,
                  category: details.category,
                  excerpt: details.excerpt,
                )
              get_blog_entry_details_impl(rest, details)
            }
            "title" -> {
              let content = content |> string.trim
              let details =
                BlogEntryDetails(
                  publish_date: details.publish_date,
                  title: content,
                  author: details.author,
                  category: details.category,
                  excerpt: details.excerpt,
                )
              get_blog_entry_details_impl(rest, details)
            }
            "category" -> {
              let content = content |> string.trim
              let details =
                BlogEntryDetails(
                  publish_date: details.publish_date,
                  title: details.title,
                  author: details.author,
                  category: content,
                  excerpt: details.excerpt,
                )
              get_blog_entry_details_impl(rest, details)
            }
            "author" -> {
              let content = content |> string.trim
              let details =
                BlogEntryDetails(
                  publish_date: details.publish_date,
                  title: details.title,
                  author: content,
                  category: details.category,
                  excerpt: details.excerpt,
                )
              get_blog_entry_details_impl(rest, details)
            }
            "excerpt" -> {
              let content = content |> string.trim
              let details =
                BlogEntryDetails(
                  publish_date: details.publish_date,
                  title: details.title,
                  author: details.author,
                  category: details.category,
                  excerpt: content,
                )
              get_blog_entry_details_impl(rest, details)
            }
            _ -> get_blog_entry_details_impl(rest, details)
          }
        }
        Error(_) -> get_blog_entry_details_impl(rest, details)
      }
    }
  }
}

fn get_blog_entry_details(
  frontmatter: String,
) -> Result(BlogEntryDetails, Nil) {
  let lines = frontmatter |> string.split("\n")
  let details = BlogEntryDetails("", "", "", "", "")
  use details <- result.try(get_blog_entry_details_impl(lines, details))
  Ok(details)
}

fn make_blog_entry(
  path: String,
  re: regexp.Regexp,
) -> Result(BlogEntry, String) {
  case read_file(path) {
    Ok(content) -> {
      use base <- result.try(
        split_on_yaml_frontmatter(re, content)
        |> result.map_error(fn(_) { "Expected to find a frontmatter" }),
      )
      use details <- result.try(
        get_blog_entry_details(base.frontmatter)
        |> result.map_error(fn(_) { "Unexpected field in frontmatter" }),
      )
      let name = path |> string.replace(".md", ".html")
      Ok(BlogEntry(
        content: base.content,
        details: details,
        name: "generated/" <> name,
      ))
    }
    Error(e) -> Error(e |> simplifile.describe_error)
  }
}

fn render_to_html(content: String) -> String {
  erlmark_gleam.to_html(content)
}

fn render_template(entry: BlogEntry, template: String) -> String {
  let with_title =
    template |> string.replace("{{ title }}", entry.details.title)
  let with_excerpt =
    with_title |> string.replace("{{ excerpt }}", entry.details.excerpt)
  let with_author =
    with_excerpt |> string.replace("{{ author }}", entry.details.author)
  let with_category =
    with_author |> string.replace("{{ category }}", entry.details.category)
  let with_publish =
    with_category
    |> string.replace("{{ publishDate }}", entry.details.publish_date)
  let with_content =
    with_publish
    |> string.replace("{{ content }}", render_to_html(entry.content))
  with_content
}

fn render_blog_list_entry(entry: BlogEntry, template: String) -> String {
  let with_title =
    template |> string.replace("{{ title }}", entry.details.title)
  let with_excerpt =
    with_title |> string.replace("{{ excerpt }}", entry.details.excerpt)
  let with_category =
    with_excerpt |> string.replace("{{ category }}", entry.details.category)
  let with_url =
    with_category
    |> string.replace(
      "{{ url }}",
      "./"
        <> string.remove_prefix(
        string.replace(entry.name, "generated/blog", ""),
        "/",
      ),
    )
  with_url
}

fn sort_by_date(entries: List(BlogEntry)) -> List(BlogEntry) {
  entries
  |> list.sort(fn(a, b) {
    string.compare(b.details.publish_date, a.details.publish_date)
  })
}

fn render_blog_list(
  entries: List(BlogEntry),
  entry_template: String,
  list_template: String,
) -> String {
  let sorted_entries = sort_by_date(entries)
  let rendered_entries =
    sorted_entries
    |> list.map(fn(x) { render_blog_list_entry(x, entry_template) })
  let concatenated = rendered_entries |> string.join("\n\n")
  let blog_list = list_template |> string.replace("{{ entries }}", concatenated)
  blog_list
}

fn md_blog_to_html_page(
  entry: BlogEntry,
  template: String,
) -> #(String, String) {
  let rendered = render_template(entry, template)
  #(entry.name, rendered)
}

pub fn main() -> Nil {
  let assert Ok(blog_template) = read_file("pages/blog.tpl")
    as "Could not read pages/blog.tpl"
  let assert Ok(blog_list_template) = read_file("pages/blog-list.tpl")
    as "Could not read pages/blog-list.tpl"
  let assert Ok(blog_list_entry_template) =
    read_file("pages/blog-list-entry.tpl")
    as "Could not read pages/blog-list-entry.tpl"
  let assert Ok(_) = ensure_dir("generated") as "Could not ensure generated/"
  let assert Ok(_) = ensure_dir("generated/blog")
    as "Could not ensure generated/blog"
  let assert Ok(dir_entries) = read_dir("blog")
  let assert Ok(re) = regexp.from_string("---")
  let assert Ok(entries) =
    list.try_map(dir_entries, fn(x) { make_blog_entry(x, re) })
  let contents =
    entries |> list.map(fn(x) { md_blog_to_html_page(x, blog_template) })
  let blog_index =
    render_blog_list(entries, blog_list_entry_template, blog_list_template)
  let assert Ok(_) = contents |> list.try_map(fn(x) { write_file(x.0, x.1) })
  let assert Ok(_) = write_file("generated/blog/index.html", blog_index)
  io.println("Done compiling blog markdown to html pages")
}
