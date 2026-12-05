# Project 7 — Chicago Crime, Movie Revenue, and Weather

Do slow days at the movies and bad weather move crime? This project
builds one daily dataset for Chicago from 2010 onward — crime incidents,
movie revenue, and weather — and uses it to work through two published
arguments: Dahl and Della Vigna on movie revenue and crime, and Cohn on
weather and crime.

## The code file

### `code/chicago_crime_movie_revenue_weather.qmd`

A Quarto document answering five questions:

1. **Obtain and check the Chicago weather data.** Loads the saved NOAA
   daily summaries for Chicago, checks their coverage, and refreshes
   them from NOAA's service when the saved file ends early.
2. **Dahl and Della Vigna.** Sets up their argument — that movie
   attendance pulls potential offenders into theaters — before testing
   it on the Chicago data.
3. **Movie revenue and crime.** Builds the daily dataset: Chicago
   incident records (assault, burglary, robbery, homicide, classified
   through the IUCR lookup) joined to daily Box Office Mojo revenue,
   converted to January 2010 dollars with the CPI. Then compares the
   revenue–crime relationship across the four crime types.
4. **Cohn.** Sets up Cohn's findings on weather and crime.
5. **Weather and crime.** Tests whether crime varies with precipitation
   and with temperature, compares the pattern across crime types, and
   assesses Cohn's findings against the Chicago evidence — including a
   check on precipitation on above-freezing days, which is where the
   argument gets delicate.

The rendered report is in `output/`.

## Data

- Chicago crime incident records (an `.RData` file, loaded at render
  time) with the separate IUCR category lookup table.
- `Box_Office_Mojo_Daily.csv` — daily movie revenue.
- `chicago_weather.csv` — NOAA daily summaries for Chicago; the
  document can refresh it from NOAA when it runs out of date.
- `CPIAUCNS.csv` — US CPI (FRED), used to express revenue in January
  2010 dollars.
- Raw data is not tracked in this repo. See `data/README.md`.

## Packages

`dplyr`, `tidyr`, `ggplot2`.

## Notes on the files in this repo

The code and report are the author's originals, renamed from
`Weather3.qmd` / `Weather3.html` to match this series' naming. No code
was changed. One thing to know before rendering: the document takes the
crime file and its column names as parameters (`params:` in the YAML
header), so a render needs those set for the local copy of the data.

## Status

Complete.
