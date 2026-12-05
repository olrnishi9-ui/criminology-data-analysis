# Project 6 — Box Office Data Sources: Box Office Mojo vs The Numbers

Two websites publish daily box office grosses for the US: Box Office Mojo
and The Numbers. They look interchangeable, but they do not always agree.
This project scrapes one of them, loads both full datasets, and runs five
data-quality tests to decide which source is more reliable — the kind of
check that has to happen before any analysis built on the data can be
trusted.

## The report

### `output/box_office_sources_report.html`

A rendered Quarto report (published November 11, 2026), in three parts:

1. **Scrape 3 pages from boxofficemojo.com** (January 1–3, 2010). A
   method demonstration: `scan()` pulls each daily page in as one long
   string and regular expressions cut it into table rows, with a pause
   between requests so the site is not taxed. Only 3 pages are scraped;
   the full data below comes from files.
2. **Load the full data.** The Box Office Mojo daily file (provided via
   Canvas) and the `movieData` file from The Numbers (from class).
3. **Compare the two sources.** Top movie on July 4 from 2010 to the
   present; total revenue by year and where the percent difference is
   largest; the daily gross of *Born to be Wild 3D*; then five tests:
   missing days, movies listed per day, whether the same movie on the
   same day shows the same gross in both, movies that appear in only one
   source, and data quality (duplicates, zeros, missing values).

### What the comparison found

- About 228,000 movie-days appear in both sources, and about **99% of
  them agree exactly** on the gross. For big films, either source works.
- Box Office Mojo lists more movies every year — about 5–8 more per day
  in 2012–2019 — because it follows small films to the end of their runs.
- The Numbers has **duplicate rows** (the same movie, day and gross
  twice) and two $0 rows. Box Office Mojo has neither, though it has a
  6-day COVID gap and messier titles.
- About 1,480 titles appear only on Box Office Mojo ($6.7B of gross)
  and about 1,750 only on The Numbers ($9.9B).
- The report's conclusion: Box Office Mojo looks more reliable for
  this data.

## Data

- Box Office Mojo daily grosses, https://www.boxofficemojo.com — 3
  pages scraped directly; the full daily file was provided via Canvas.
- The Numbers daily grosses (`movieData`), from class:
  https://www.the-numbers.com
- Raw data is not tracked in this repo. See `data/README.md`.

## Packages

`dplyr`, `tidyr`, plus base R (`scan()` and regular expressions) for
the scraping.

## Notes on the files in this repo

Only the rendered report was kept for this project, so `code/` is
empty: the Quarto source was not among the files sent for upload. The
report itself contains the full code, folded into the page. If the
`.qmd` source turns up, it belongs in `code/` and this note comes out.

## Status

Complete.
