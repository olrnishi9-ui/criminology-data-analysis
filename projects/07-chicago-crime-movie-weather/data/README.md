# Data notes — Chicago Crime, Movie Revenue, and Weather

Four inputs, joined by date into one daily dataset from 2010-01-01:

- **Chicago crime incidents** — an `.RData` file of incident records,
  passed to the document as the `crime_file` parameter, with a separate
  IUCR lookup table that maps IUCR codes to crime categories. The
  analysis uses four types: ASSAULT, BURGLARY, ROBBERY, HOMICIDE.
- **Movie revenue** — `Box_Office_Mojo_Daily.csv`, daily grosses from
  Box Office Mojo (see Project 06 for a reliability check of this
  source).
- **Weather** — `chicago_weather.csv`, NOAA Daily Summaries for
  Chicago. The document checks its coverage and can refresh it from
  NOAA's Daily Summaries service when the saved file ends early.
- **Prices** — `CPIAUCNS.csv`, the US Consumer Price Index from FRED,
  used to convert daily revenue to January 2010 dollars.

Raw data files in this folder are ignored by git (see the repo
`.gitignore`).
