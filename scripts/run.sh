#!/bin/bash

gleam export escript
./website_compiler
cp pages/index.html generated/
cp -r static generated/
