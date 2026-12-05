# Philadelphia police officer-involved shootings
# CRIM 6002


# Before class ------------------------------------------
# Install Chrome or Chromium for the chromote section
# install.packages(c("lubridate", "jsonlite", "sf",
#                    "leaflet", "dplyr",
#                    "tidyr", "foreach", "chromote",
#                    "rvest", "purrr","geojsonsf",
#                    "viridis", "httr2", "units"))
#
# Confirm all Boundaries_PSA shapefile components are in
#   08_shapefiles_and_data
#
# Optional OpenAI API preparation
#   API billing is separate from a ChatGPT subscription
#   create a project key, store it in ~/.Renviron, and
#      restart R
#   set a low spending limit before running batch
#      extraction
#   never place the key in this script



# Introduction ------------------------------------------

# Philadelphia publishes OIS records dating to 2016
# This lesson combines browser automation, text extraction, geocoding, spatial joins, and LLM coding

library(lubridate)
library(jsonlite)
library(sf)
library(leaflet)
library(dplyr)
library(tidyr)
library(foreach)

library(chromote) # steer Chrome from R
library(rvest)    # helpful web scraping tools
library(purrr)    # for pluck()


# Scraping the OIS data ----------------------------------------------------

# chromote controls a hidden Chrome browser and works with
#    the live DOM
browser <- ChromoteSession$new()

# Good idea to setup the browser to close when we exit R
on.exit(browser$close(), add = TRUE)


# Optional browser view for watching the interaction
browser$view()

# Navigate to the PPD OIS page and wait for it to load
browser$go_to("https://www.phillypolice.com/accountability/ois/")

# Changing the DOM can change the local display
#   change table's 25th row and 2nd column to 3718 Locust
#   the tactic behind "refund/overpayment scams"
browser$Runtime$evaluate("document.querySelector('#data-table-ois tr:nth-child(25) td:nth-child(2)').textContent = '3718 Locust Walk';")


# Extract the live DOM after JavaScript has run

# get the ID of the main HTML
html <- browser$DOM$getDocument()$root$nodeId
html
# pull in raw html source code, like view page source or scan()
page_html <- browser$DOM$getOuterHTML(nodeId = html)$outerHTML
# page_html is one long string of HTML code
#   look at a few lines
page_html |>
   substring(1,1500)


# Convert the HTML string to an rvest document
page <- read_html(page_html)
page

page |> html_elements("table")

# Extract the data-table-ois by name
page |>
   html_elements("table#data-table-ois") |>
   html_table() |>
   data.frame()

# Preserve incident-detail URLs for later text scraping
page |>
   html_elements("table#data-table-ois") |>
   html_elements("tbody a") |>
   html_attr("href")

# Test whether the pagination control is disabled

# check whether there is a disabled Next button
browser$Runtime$evaluate(
  expression = 'document.
                   querySelector("a.paginate_button.next").
                   classList.
                   contains("disabled");') |>
   pluck("result","value")

# previous querySelector is risky. May be several Next
#     buttons
#   instead call it by name
#   to find name of button
#      in browser right-click button, select Inspect
#      <a class="paginate_button next" aria-controls="data-table-ois" role="link" data-dt-idx="next" tabindex="0" id="data-table-ois_next">Next</a>
#      id argument gives the name of the button
browser$Runtime$evaluate(
  expression = 'document.
                   querySelector("#data-table-ois_next").
                   classList.
                   contains("disabled");') |>
   pluck("result","value")


# Click the "Next" button
browser$Runtime$evaluate(
  expression = 'document.
                   querySelector("#data-table-ois_next").
                   click();')

# Scrape every displayed page until Next is disabled
# Page structure and element names can change when a site is redesigned
# This loop opens a browser and takes several minutes

# reset page to beginning
browser$go_to("https://www.phillypolice.com/accountability/ois/")
# give the browser additional time to fully load page
Sys.sleep(5)
# force scroll to bottom so we can watch!
browser$Runtime$evaluate("window.scrollTo(0, document.body.scrollHeight);")

# store results from each page in ois (a list of data frames)
ois <- list()
isFinished <- FALSE
iPage <- 1
while(!isFinished)
{
  message(paste0("Read HTML from page ",iPage))
  # get ID of main HTML
  html <- browser$DOM$getDocument()$root$nodeId
  # raw html source code
  page_html <- browser$DOM$getOuterHTML(nodeId = html)$outerHTML
  # parse the HTML into a structured document
  page <- read_html(page_html)

  # Pull the table
  #   page actually has 4 tables. 3rd one has the OIS data
  oisTable <- page |>
    html_elements("table#data-table-ois")

  # extract the table text to a data frame
  ois[[iPage]] <- oisTable |>
     html_table() |>
     data.frame()
  message("Read in ", nrow(ois[[iPage]]), " rows")

  # extract the URLs from each row
  oisURLs <- oisTable |>
    html_elements("tbody a") |> # get all <a> tags in the table body
    html_attr("href")
  ois[[iPage]]$url <- oisURLs

  # is "Next" button disabled?
  isFinished <- browser$Runtime$evaluate(
    expression = 'document.
                     querySelector("#data-table-ois_next").
                     classList.
                     contains("disabled");') |>
     pluck("result","value")

  if(!isFinished)
  {
    # Click the "Next" button
    browser$Runtime$evaluate(
      expression = 'document.
                       querySelector("#data-table-ois_next").
                       click();')
    Sys.sleep(2)
    iPage <- iPage + 1
  }
}
# close the browser
browser$close()

# combine pages into single data frame
#   drop year since we are going to extract the actual date later
ois <- bind_rows(ois) |>
  select(-Year) |>
  rename(id = Title,
         location  = Location,
         subInjury = Subject.Injury,
         subArrest = Subject.Arrested,
         offInjury = Officer.Injury)


# Confirm the first and last records before continuing
head(ois)
tail(ois)


# Extracting OIS incident details ------------------------------------------

# Incident narratives are stored in div.ois-content-area
read_html(ois$url[1]) |>
   html_element("div.ois-content-area") |>
   html_text() |>
   trimws() # trim whitespace

# Visit each incident page and retain prior results when one page fails
# This can take several minutes
ois$text <- NA
for(i in 1:nrow(ois))
{
   message(paste0("Incident: ",i))
   a <- try( read_html(ois$url[i]) )

   if(inherits(a, "try-error"))
   { # in case a page does not exist
      message(paste0("Could not access webpage for ", ois$id[i]))
   } else
   {
      # grab text between <div class="ois-content-area"> and </div>
      ois$text[i] <- a |>
         html_element("div.ois-content-area") |>
         html_text() |>
         trimws()
   }
}

ois$text |> substring(1, 30)


# Extracting dates from text -----------------------------------------------

# Narrative dates appear in several formats
# Start with spelled-out month names and then handle numeric dates

# extract dates in January 11, 2024 format
#    (?x) - ignore spaces and newlines
#         lets me break regex into several lines
#    (?s) - allows .* to include \n
#    both (?x) and (?s) require perl=TRUE
#    \s - whitespace (spaces, tabs, line feeds, carriage return)
a <- gsub("(?xs)
  .*?(January|February|March|April|May|June|
         July|August|September|October|November|December)
  \\s* ([0-9]{1,2})
  ( , \\s* (20[0-9]{2}) )?.*",
          "\\1 \\2\\3", ois$text, perl=TRUE)


# Incident IDs supply the year when a narrative omits it
a[nchar(a) < 20]

a[nchar(a) < 20 & !grepl("20[0-9]{2}", a)]
# first two digits of id have the year
i <- nchar(a) < 20 & !grepl("20[0-9]{2}", a)
paste0(a[i], ", 20", substring(ois$id[i],1,2))

# Lazy matching stops at the first date-like substring
# get the remaining dates in #/#/# or #-#-# format
#   .*  is "greedy" and will absorb as much as possible
#   .*? is "lazy" and will stop at the first pattern match
gsub(".*?([0-9]{1,2}[/-][0-9]{1,2}[/-](20)?[1-2][0-9]).*",
     "\\1",
     a[nchar(a) > 20])


# Combine the date formats and parse the result with lubridate
ois <- ois |>
   mutate(date = gsub(
      "(?xs)
  .*?(January|February|March|April|May|June|
   July|August|September|October|November|December)
  \\s* ([0-9]{1,2})
  ( , \\s* (20[0-9]{2}) )?.*",
      "\\1 \\2\\3", text, perl=TRUE),
      date = if_else(nchar(date)<20, date, NA),
      date = if_else(!is.na(date) & !grepl("20[0-9]{2}", date),
                     paste0(date, ", 20", substring(id,1,2)),
                     date),
      date = if_else(
         is.na(date),
         gsub(".*?([0-9]{1,2}[/-][0-9]{1,2}[/-](20)?[1-2][0-9])[^0-9].*",
              "\\1", text),
         date),
      date = mdy(date))


# Cross-tabulate extracted years against incident IDs as a validation check
table(year(ois$date), substring(ois$id,1,2))

# Geocoding the OIS locations ----------------------------------------------
# ArcGIS online geocoder
#   Note that this approach sends all the addresses to an
#     online service. Do not use for sensitive data
#     (patient records, non-public data, etc.)
#   DeGAUSS is a local geocoder for sensitive data
#     https://degauss.org/dht/articles/calling-degauss-from-R.html

# replace special characters with ASCII codes
URLencode("38th and Walnut, Philadelphia, PA")

url <- "https://geocode.arcgis.com/arcgis/rest/services/World/GeocodeServer/findAddressCandidates?f=json&singleLine=38th%20and%20Walnut,%20Philadelphia,%20PA&outFields=Match_addr,Addr_type"

# Inspect one raw JSON response before parsing it
scan("https://geocode.arcgis.com/arcgis/rest/services/World/GeocodeServer/findAddressCandidates?f=json&singleLine=38th%20and%20Walnut,%20Philadelphia,%20PA&outFields=Match_addr,Addr_type",
     what="", sep="\n")

# fromJSON() converts JSON objects and arrays into R lists and data frames
library(jsonlite)
fromJSON("https://geocode.arcgis.com/arcgis/rest/services/World/GeocodeServer/findAddressCandidates?f=json&singleLine=38th%20and%20Walnut,%20Philadelphia,%20PA&outFields=Match_addr,Addr_type")

# Wrap URL construction and JSON parsing in a reusable geocoding function
geocodeARCGIS <- function(address)
{
   paste0("https://geocode.arcgis.com/arcgis/rest/services/World/GeocodeServer/findAddressCandidates?f=json&singleLine=",
          URLencode(address),
          "&outFields=Match_addr,Addr_type") |>
      fromJSON()
}

# Geocode one familiar location and verify it on a map
gcPenn <- geocodeARCGIS("3718 Locust Walk, Philadelphia, PA") |>
   pluck("candidates") |>
   head(1) |>
   mutate(lon = location$x,
          lat = location$y)

leaflet(width = 1200, height = 800) |>
   addTiles() |>
   setView(lng=gcPenn$lon, lat=gcPenn$lat, zoom=18) |>
   addCircleMarkers(lng=gcPenn$lon,
                    lat=gcPenn$lat)


# Normalize address language before sending requests to the geocoder
# & -> and for geocoding
grep('&', ois$location, value=TRUE)
grep("[Bb]lock", ois$location, value=TRUE)
grep("[Nn]ear", ois$location, value=TRUE)

# Convert block descriptions to mid-block addresses
# Remove near and replace ampersands with and
ois <- ois |>
   mutate(location = gsub("&","and",location),
          location = gsub("00 [Bb]lock( of)?", "50",
                          location),
          location = gsub("[Uu]nit [Bb]lock( of)?",
                          "50", location),
          location = gsub("[Nn]ear ", "", location))

# Narratives contain missing location details
ois |>
  filter(grepl("[Ww]ithheld", location)) |>
  pull(text)

# Review unusual addresses against the incident narratives
ois |>
  filter(id %in% c("16-30","16-10","17-08")) |>
  select(id, location, text)

# Correct known records and append Philadelphia to constrain the search
ois <- ois |>
   filter(id != "16-26") |>  # not police shooting
   mutate(location = recode_values(id,
      "16-18" ~ "3250 Wellington Street",
      # two locations, let's use the first one
      "16-10" ~ "5750 N. Broad Street",
      # pick the location where the police shooting occurred
      "16-30" ~ "4850 Sansom Street",
      # the Philly location
      "17-08" ~ "5600 Whitby Avenue",
      default = location),
      location = # add the city
         paste0(location,", Philadelphia, PA"))

# Test one address before starting the full geocoding loop
# Retain coordinates, matched address, score, and candidate type
a <- geocodeARCGIS(ois$location[1])
# collect (long,lat), matched address, address match score, and location type
a$candidates$location$x[1]
a$candidates$location$y[1]
a$candidates$address[1]
a$candidates$score[1]
a$candidates$attributes$Addr_type[1]

# Full ArcGIS geocoding loop takes about three minutes
# A loop preserves earlier results if a later request fails
geoInfo <- vector("list", nrow(ois))
for(i in 1:nrow(ois))
{
  message(paste0("#", i, " Address: ", ois$location[i]))
  a <- geocodeARCGIS(ois$location[i])

  geoInfo[[i]] <-
     data.frame(lon       = a$candidates$location$x[1],
                lat       = a$candidates$location$y[1],
                addrmatch = a$candidates$address[1],
                score     = a$candidates$score[1],
                addrtype  = a$candidates$attributes$Addr_type[1])
}
geoInfo <- geoInfo |> bind_rows()
ois <- ois |> bind_cols(geoInfo)


# Check for crazy lat,lon
stem(ois$lat)
stem(ois$lon)

# StreetName matches are not specific locations
#    and require review
# Match scores and address types are diagnostic,
#    not guarantees of correctness
ois |> count(addrtype)
ois |>
   filter(addrtype=="StreetName") |>
   select(id, location, addrmatch)

# Visually verify unusual or important locations
ois |>
   filter(id=="25-05") |>
   leaflet(width = 1200, height = 800) |>
   addTiles() |>
   addCircleMarkers(~lon, ~lat,
                    radius=3, stroke=FALSE,
                    fillOpacity = 1) |>
   addPopups(~lon, ~lat, ~location)


ois |>
   filter(id=="25-01") |>
   leaflet(width = 1200, height = 800) |>
   addTiles() |>
   addCircleMarkers(~lon, ~lat,
                    radius=3, stroke=FALSE,
                    fillOpacity = 1) |>
   addPopups(~lon, ~lat, ~location)
# text and news put this 1 mile from Belmont/Edgely
geocodeARCGIS("3600 Chamounix Drive, Philadelphia, PA") # still StreetName
geocodeARCGIS("Chamounix Drive and Ford Ave, Philadelphia, PA")

ois |>
   filter(id=="21-14") |>
   leaflet(width = 1200, height = 800) |>
   addTiles() |>
   addCircleMarkers(~lon, ~lat,
                    radius=3, stroke=FALSE,
                    fillOpacity = 1) |>
   addPopups(~lon, ~lat, ~location)
# lookup on Google Maps, text says behind the school


# Record manual coordinate corrections with a transparent audit trail
ois <- ois |>
   mutate(lat = recode_values(id,
                              "21-14" ~ 39.975984,
                              "25-01" ~ 39.99711,
                              default = lat),
          lon = recode_values(id,
                              "21-14" ~ -75.203309,
                              "25-01" ~ -75.20474,
                              default = lon))


# Map all incidents, narratives in popups for checking
ois |>
   leaflet(width = 1200, height = 800) |>
   addTiles() |>
   addCircleMarkers(
      ~lon, ~lat,
      radius=4, stroke=FALSE,
      fillOpacity = 1,
      popup = paste("<b>",ois$location,"</b><br>",
                    ois$text),
      popupOptions =
         popupOptions(autoClose = TRUE,
                      closeOnClick = FALSE))


# Working with shapefiles and coordinate systems --------
# load PPD shapefile
#    https://opendataphilly.org/datasets/police-service-areas/
#    modify the path to the .shp file if needed here
#    like "Boundaries-PSA/Police_Service_Areas.shp"
#    even though it looks like we're just loading .shp
#       all other Boundaries_PSA files are needed too
#       Shapefiles require the companion .dbf, .prj,
#         and .shx files
#       .prj file supplies the coordinate reference system

library(sf)
PPDmap <- st_read("08_shapefiles_and_data/Boundaries_PSA.shp")


# GeoJSON is a single-file alternative but may use different field names
#   see https://opendataphilly.org/datasets/police-service-areas/
library(geojsonsf)
PPDmap <- geojson_sf("https://opendata.arcgis.com/datasets/8dc58605f9dd484295c7d065694cdc0f_0.geojson")


# sf objects are data frames with a geometry column
PPDmap |> select(psa_num, geometry)


# Polygon centroids provide convenient label locations
# A centroid may fall outside an irregular polygon

plot(st_geometry(PPDmap))
axis(side=1, cex.axis=0.7) # add x-axis
axis(side=2, cex.axis=0.7) # add y-axis
# extract the center points of each PSA
a <- st_coordinates(st_centroid(st_geometry(PPDmap)))
# add the PSA number to the plot
text(a[,1], a[,2], PPDmap$psa_num, cex=0.5)


# Inspect the coordinates stored in one polygon
a <- st_coordinates(PPDmap$geometry[1])
head(a)
tail(a)


# Overlay additional features using coordinates from the geometry
plot(st_geometry(PPDmap))
axis(side=1, cex.axis=0.7)
axis(side=2, cex.axis=0.7)
a <- st_coordinates(st_centroid(st_geometry(PPDmap)))
text(a[,1], a[,2], PPDmap$psa_num, cex=0.5)
a <- st_coordinates(PPDmap$geometry[1])
lines(a[,1], a[,2], col="red", lwd=3)


# Leaflet expects longitude-latitude coordinates
PPDmap |>
   leaflet(width = 1200, height = 800) |>
   addPolygons(weight=1, label=~psa_num) |>
   addTiles()


# Coordinate systems -------------------------------------------------------
# lcc=Lambert Conformal Conic
# NAD83=North American Datum
# WGS84=World Geodetic System
#    earth is not an ellipsoid but within some regions it is close

# Might need to transform to longlat so geocoded points can be overlaid
#   Projection parameters from proj4js
#   http://spatialreference.org/ref/epsg/
#   http://projfinder.com/ can help figure out projections, like Minneapolis

# A CRS defines how coordinates correspond to locations on Earth
st_crs(PPDmap)

# EPSG 3857 is common for web maps and uses meters
#   Pseudo-Mercator projection (Google Maps, ESRI,
#     OpenStreetMaps)
#   West Wing clip
#     https://www.youtube.com/watch?v=eLqC3FNNOaI
PPDmap <- st_transform(PPDmap, crs=3857)
st_crs(PPDmap)

# EPSG 2272 is tuned to southern Pennsylvania
#   and uses feet
PPDmap <- st_transform(PPDmap, crs=2272)
st_crs(PPDmap)

# Transform both layers to the same CRS before overlaying or joining
PPDmap <- st_transform(PPDmap, crs=4326)

# Transparent points make overlapping incidents visible
plot(st_geometry(PPDmap), axes=TRUE, cex.axis=0.7)
points(lat~lon, data=ois, col=rgb(1,0,0,0.5), pch=16)


# Spatial joins -----------------------------------------

# Convert geocoded longitude and latitude columns
#   into sf point geometry
ois <- st_as_sf(ois,
                coords=c("lon","lat"),
                crs=4326)
ois |> select(-text, -url, -addrmatch)

# Plot the point and polygon layers together as a visual check
plot(st_geometry(PPDmap), axes=TRUE, cex.axis=0.7)
plot(st_geometry(ois),
     add=TRUE,
     col=rgb(1,0,0,0.5),
     pch=16)


# A spatial join assigns each OIS point to the PSA
#   polygon containing it
# Warnings about planar coordinates, EPSG 2272 gives
#   more accurate results
PSAlookup <- ois |>
  st_join(PPDmap |> select(psa_num))
PSAlookup |>
   select(id, date, location, psa_num, geometry) |>
   head()

# Identify and map the PSA with the largest OIS count
PSAlookup |>
   count(psa_num) |>
   slice_max(n) |>
   st_drop_geometry()

plot(st_geometry(PPDmap), axes=TRUE, cex.axis=0.7)
PSAlookup |>
   right_join(PSAlookup |>
                 count(psa_num) |>
                 slice_max(n) |>
                 st_drop_geometry(),
              by="psa_num") |>
  st_geometry() |>
  plot(add=TRUE, col=rgb(0,1,0,0.5), pch=16)


# Spatially join a familiar point to find its PSA

gcPenn

st_as_sf(gcPenn,
         coords=c("lon","lat"),
         crs=4326) |> # tell R coords are lon/lat
   st_join(PPDmap) |>
   select(psa_num)


# Highlight OIS incidents in Penn's PSA

plot(st_geometry(PPDmap), axes=TRUE, cex.axis=0.7)
PSAlookup |>
  filter(psa_num=="183") |>
  st_geometry() |>
  plot(add=TRUE, col="blue", pch=16)


# Coloring a map by a feature value ----------------------------------------

# Count incidents by PSA and retain zero-count polygons

# merge the shooting count into the PPDmap data
PPDmap <- PPDmap |>
   left_join(PSAlookup |>
                count(psa_num) |>
                st_drop_geometry(),
            by=join_by(psa_num)) |>
  rename(nShoot=n) |>
  mutate(nShoot=replace_na(nShoot, 0))

head(PPDmap)


# Inspect the distribution before choosing map categories
hist(PPDmap$nShoot,
     xlab="Number of OISs",
     ylab="Number of PSAs",
     main="")

# cut() converts counts into intervals for a discrete palette
PPDmap <- PPDmap |>
  mutate(catShoot =
           cut(nShoot,
               breaks=c(0,1,2,3,4,8,Inf),
               right=FALSE))


# Color codes contain red, green, blue, and transparency components
a <- data.frame(catShoot = levels(PPDmap$catShoot),
                col      = rev(heat.colors(6,1)))
a
# some other color options
#    col = rev(rainbow(6,1))
#    or generate a range of red colors
#    col = rgb(seq(0,1,length=6),0,0,1)


# Join the color lookup to the polygons and label their counts
# Centroid warnings remind us that polygons are being reduced to points

# match the color to category
PPDmap <- PPDmap |>
  left_join(a, by=join_by(catShoot))

PPDmap |>
  st_geometry() |>
  plot(col=PPDmap$col, border="black")
# add the number of shootings
#   warning is reminder that it is collapsing polygon data down to a point
b <- st_coordinates(st_centroid(PPDmap))
text(b[,1], b[,2], PPDmap$nShoot, cex=0.7)


# sf provides a default thematic-map plotting method
PPDmap |>
  select(nShoot) |>
  plot(main="")


# HCL palettes can improve ordinal color interpretation
PPDmap |>
  select(nShoot) |>
  plot(main="",
       pal = hcl.colors(6, "YlOrRd", rev = TRUE),
       nbreaks = 6)


# Viridis is colorblind-friendly and perceptually uniform
# classic viridis palette
library(viridis)
PPDmap |>
  select(nShoot) |>
  plot(main="",
       pal = viridis_pal(option="D"),
       nbreaks = 12)


# Finish with an interactive PSA map
PPDmap <- PPDmap |>
  mutate(label = paste("PSA:",psa_num, "Count:",nShoot))

PPDmap |>
   leaflet(width = 1200, height = 800) |>
   addPolygons(weight=1, col=~col, label=~label) |>
   addTiles()



