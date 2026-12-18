# Contributing to vtok

Thanks for helping. Small, focused changes with tests are the easiest to
review.

## Setup

You need V 0.5.2 or newer (developed on 0.5.2; CI runs the latest V
release). The commands below assume `v` is on your `PATH`. On this machine the
reference compiler is `D:\MyProjects\v\v.exe`.

## Build

```sh
v -o vtok .
```

On Windows the output is `vtok.exe`.

## Test

```sh
v test .
```

`v test .` runs every `*_test.v` under the project. (`v test ./...` silently
runs nothing on V 0.5.2 - avoid it.)

## Format and vet

```sh
v fmt -w .
v vet .
```

CI verifies formatting with `v fmt -verify .`, so run `v fmt -w .` before
committing.

## Filter contract

A filter compresses the merged stdout and stderr of one command family.
Implement the `Filter` interface from `filter/filter.v`:

```v
pub interface Filter {
	label() string                       // short name recorded in stats
	matches(argv []string) bool          // does this filter handle argv?
	compress(raw string, argv []string) !string // reduced output, or an error to refuse
}
```

`argv` is the command as run, so a cut marker can name the exact command
(`vtok bypass git diff HEAD~1 -- README.md`) instead of only the command family.
`command_text(argv)` rebuilds it with the arguments that contain spaces quoted.

Register your filter in your module's `*_filters()` function
(`vlang_filters()`, `git_filters()`, `fs_filters()`); `all()` collects them,
most specific first. A filter that returns an error, or output that is not
smaller than the raw text, is skipped by the guard and raw output is printed
instead.

## Every filter needs

- A golden fixture test: a raw input fixture and the exact expected
  compressed output, so behavior changes show up as a diff.
- The never-worse invariant: compression is only applied when it is smaller.
- The never-hide invariant: anything cut carries a marker and how to get the
  full text (`vtok bypass <command>`).
- Matching tests for the argv shapes it claims, including the negative ones.

## Pull requests

- Keep each PR to one topic.
- Include the test output you ran.
- Update README.md when behavior or the CLI surface changes.
- By contributing you agree your work is released under the MIT license.
