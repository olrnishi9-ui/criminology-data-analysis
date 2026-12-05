# Project 8 — Philadelphia Police Shootings: Hospital Destinations

When Philadelphia police shoot someone, which hospital are they taken
to — and is it the nearest one? This project works with the
Philadelphia Police Department's officer-involved shooting (OIS)
records and answers that question for the 159 incidents in the course
narratives.

## The two code files

### 1. `code/working_with_ppd_shootings_in_class.R` — building the data (in-class, CRIM 6002)

The lesson file. It assembles the OIS dataset by combining several
techniques: browser automation (`chromote`) to work through the
department's pages, text extraction from the incident narratives,
geocoding, and spatial joins against the Police Service Area (PSA)
boundaries, ending in an interactive Leaflet map of the shootings.

### 2. `code/ppd_shootings_hospital_assignment.R` — the assignment (Questions 1–4)

Continues the class file in the same R session, using its `ois`
dataset:

1. **Assign hospitals.** Each incident's narrative was read by hand;
   the hospital named in it is attached to the record (159 narratives,
   nine hospitals named, Temple and Penn Presbyterian most often).
2. **Map the hospitals.** Fifteen Philadelphia hospitals, plotted on
   the PSA boundary map.
3. **Add the shootings.** The incidents are plotted in their hospital's
   colour; incidents where police transported the person but no
   hospital is named are marked separately.
4. **Calculate the percentage.** For each incident, the nearest listed
   hospital is computed with straight-line distance, with two
   corrections: Mercy Fitzgerald is excluded, and Hahnemann — closed
   in August 2019 — counts only before its closure. Confirmed police
   transport to the nearest hospital: **10 of 159 incidents (6.3%)**,
   or **10 of 91 incidents (11.0%)** in which police gunfire struck
   someone. Both figures are lower bounds, because some reports do not
   say who did the transporting.

## Data

- Officer-involved shooting records published by the Philadelphia
  Police Department, dating to 2016; the assignment works with the 159
  incidents in the course narratives.
- PSA boundaries: `Boundaries_PSA` shapefile from the course's
  materials (the assignment file downloads it from the course GitHub,
  `gregridgeway/R4crim`, if it is not already loaded).
- Hospital locations are listed in the assignment code itself.
- Raw data is not tracked in this repo. See `data/README.md`.

## Packages

`lubridate`, `jsonlite`, `sf`, `leaflet`, `dplyr`, `tidyr`, `foreach`,
`chromote`, `rvest`, `purrr`, `geojsonsf`, `viridis`, `httr2`, `units`.

## Notes on the files in this repo

The two code files were one file as submitted
(`HWK_After_line_738.R`): the class script first, then the assignment
answers from line 738. They are split here at exactly that point, the
same way Project 04 keeps its in-class file and its analysis file
separate. The only edit is a short header added to the assignment file
explaining that it continues the class script. No code was changed.
The assignment draws its maps to the RStudio plot device, so there is
no saved figure in `output/`.

## Status

Complete.
