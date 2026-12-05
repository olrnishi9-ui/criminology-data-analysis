# Project 08 - Philadelphia police shootings: hospital assignment
#
# Answers to Questions 1-4 of the CRIM 6002 officer-involved shootings
# assignment. This file continues the in-class script
# (working_with_ppd_shootings_in_class.R) and uses the objects it
# builds, in particular `ois`, the dataset of Philadelphia police
# officer-involved shootings, and `PPDmap`, the PSA boundaries.
# Run that file first, in the same R session.

# Question 1 - Assign hospitals
# Hospital assignments from reading the 159 course narratives.
read_ids <- function(x) scan(text = x, what = "", quiet = TRUE)
ids <- lapply(list(
  `Jefferson` = "26-16 25-08 22-24 22-01 20-15",
  `Temple` = "26-14 25-15 25-13 24-28 24-20 24-03 23-23 23-21
    23-14 22-27 22-26 22-14 21-10 21-09 20-34 20-33
    20-30 19-23 19-20 19-14 19-13 18-28 18-01 17-25
    17-23 17-22 17-19 17-17 16-43 16-40 16-37 16-28
    16-07",
  `Penn Presbyterian` = "26-11 24-35 24-05 22-08 22-07 22-03 21-14 20-29
    20-12 19-04 18-17 18-02 17-36 17-30 17-13 16-35
    16-32 16-29 16-13 16-12",
  `Einstein` = "25-11 25-09 24-04 23-25 23-13 23-10 22-22 21-06
    21-04 20-26 18-16 17-37 17-03 16-10",
  `Mercy Fitzgerald` = "25-02",
  `Jefferson-Torresdale` = "24-31 23-31 20-08 18-26 16-34",
  `Lankenau` = "21-15",
  `Jefferson-Frankford` = "20-32",
  `Hospital of the University of Pennsylvania` = "16-01"
), read_ids)
hospital_by_id <- setNames(rep(names(ids), lengths(ids)), unlist(ids, use.names = FALSE))
ois$hospital <- unname(hospital_by_id[ois$id])

# Question 2 - Map the hospitals

if (!inherits(get0("PPDmap"), "sf")) {
  folder <- tempfile("ppdmap-")
  dir.create(folder)
  url <- "https://raw.githubusercontent.com/gregridgeway/R4crim/HEAD/08_shapefiles_and_data/"
  
  for (ext in c("shp", "shx", "dbf", "prj")) {
    name <- paste0("Boundaries_PSA.", ext)
    download.file(paste0(url, name), file.path(folder, name),
                  mode = "wb", quiet = TRUE)
  }
  
  PPDmap <- sf::st_read(file.path(folder, "Boundaries_PSA.shp"), quiet = TRUE)
}

hospitals <- read.csv(text = "hospital,lon,lat
Penn Presbyterian,-75.19880,39.95887
Hospital of the University of Pennsylvania,-75.192681,39.950404
Temple,-75.14981,40.00544
Jefferson,-75.158646,39.949815
Jefferson-Frankford,-75.081541,40.019188
Jefferson-Torresdale,-74.981490,40.070954
Einstein,-75.144581,40.036929
Roxborough,-75.210330,40.028486
Mercy Philadelphia,-75.230263,39.952422
Hahnemann,-75.162898,39.957181
Lankenau,-75.262127,39.988446
Nazareth,-75.043471,40.058736
Methodist,-75.170118,39.921840
Episcopal,-75.130853,39.990829
Mercy Fitzgerald,-75.269392,39.926977")

hospitals <- sf::st_as_sf(hospitals, coords = c("lon", "lat"), crs = 4326)
colors <- setNames(
  c("#0072B2", "#8C3F0A", "#CC2538", "#813DA1", "#647C17",
    "#B75900", "#007A61", "#704B44", "#7A3F73", "#1C7387", "#8F7135",
    "#003E70", "#536477", "#27282D", "#BB5D86"),
  hospitals$hospital
)
city <- sf::st_transform(PPDmap, 4326)

# Switch to the RStudio plot device if a file device was left open.
devices <- dev.list()
if ("RStudioGD" %in% names(devices)) {
  invisible(dev.set(devices[["RStudioGD"]]))
} else {
  invisible(dev.new())
}

layout(matrix(1:2, nrow = 1), widths = c(2.4, 1.4))
par(mar = c(0.5, 0.5, 3, 0.5))
plot(sf::st_geometry(city), col = "#EDF0F3", border = "#CCD4DC",
     xlim = range(sf::st_bbox(city)[c("xmin", "xmax")],
                  sf::st_bbox(hospitals)[c("xmin", "xmax")]),
     ylim = range(sf::st_bbox(city)[c("ymin", "ymax")],
                  sf::st_bbox(hospitals)[c("ymin", "ymax")]),
     main = "Philadelphia hospital destinations")
plot(sf::st_geometry(hospitals), add = TRUE, pch = 23,
     col = "white", bg = colors, cex = 1.65)

# Question 3 - Add the shootings
named <- !is.na(ois$hospital)
police_transport <- read_ids("26-14 26-11 25-15 25-13 25-08 24-20 24-09 24-05 23-21
  23-14 23-10 22-26 22-24 22-22 22-14 22-08 22-07 22-01
  21-15 21-09 21-06 21-04 20-34 20-33 20-30 20-29 20-12
  20-08 19-23 19-20 19-14 19-04 18-28 18-17 17-37 17-25
  17-22 16-43 16-10")
police <- ois$id %in% police_transport
if (!inherits(ois, "sf")) {
  ois <- sf::st_as_sf(ois, coords = c("lon", "lat"), crs = 4326, remove = FALSE)
}


location <- sf::st_geometry(ois)
point_color <- unname(colors[ois$hospital])

unnamed <- police & !named
plot(location[named | unnamed], add = TRUE, pch = 21, col = "white",
     bg = ifelse(unnamed, "#737D88", point_color)[named | unnamed], cex = 1)
par(mar = rep(0, 4))
plot.new()
legend("topleft", legend = c("Hospital", "Shooting with documented hospital care"),
       pch = c(23, 21), pt.bg = "#172A39", pt.cex = c(1.5, 1), bty = "n",
       cex = 0.85, y.intersp = 1.2)
legend(0, 0.80,
       legend = c(sub("^Hahnemann$", "Hahnemann (closed 2019)", hospitals$hospital),
                  "Hospital unnamed"),
       pch = 21, pt.bg = c(colors, "#737D88"), col = "white",
       bty = "n", cex = 0.76, pt.cex = 1.4, y.intersp = 1.14)


invisible(dev.off())

# Question 4 - Calculate the percentage
# Cases with a documented PPD gunshot injury and no named treatment hospital.
shot_without_name <- read_ids("25-05 24-14 24-09 24-02 23-27 22-10 21-12 19-09 18-19
  16-30")
hit <- named | ois$id %in% shot_without_name
# Hahnemann remains on the map as a historical site.
d <- units::drop_units(sf::st_distance(ois, hospitals))
d[, hospitals$hospital == "Mercy Fitzgerald"] <- Inf
d[!is.na(ois$date) & ois$date >= lubridate::ymd("2019-08-16"),
  hospitals$hospital == "Hahnemann"] <- Inf
closest <- hospitals$hospital[max.col(-d, ties.method = "first")]
nearest <- named & ois$hospital == closest
confirmed <- sum(police & nearest)
print(round(100 * confirmed / c(hit_someone = sum(hit), all_OIS = nrow(ois),
                               named_police_transport = sum(police & named)), 1))

# Written answer:
# Confirmed PPD transport to the nearest listed hospital occurred in 10 of 159
# incidents (6.3%), or 10 of 91 incidents in which police gunfire struck someone
# (11.0%). These are lower bounds because some reports omit who transported.
