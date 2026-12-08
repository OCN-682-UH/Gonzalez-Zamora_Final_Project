# Fabiola Gonzalez Zamora

## Final Project: Palikea Mint App `README.md`

Click [here](https://01a2521b-78fb-68d2-f3d5-1fb318fcb251.share.connect.posit.cloud) to access the app!

### Project Description

- This final project is based on data from my ongoing research assessing the application of microbial transplants on the performance of endemic mint species:
  - *Phyllostegia kaalaensis & P. mollis*
- This data was collected from March 2026-September 2026, and will be updated since this is an ongoing monitoring effort. `Quarter 1` and `Quarter 2` are assessed in this edition.

### Data Sources

- Field data: collected by Fabiola Gonzalez Zamora, March-September 2026

- Rainfall: Hawai'i Climate Data Portal, Pālehua gauge (\~1km from outplanting sites)

- See `mintydictionary.csv` for detailed definitions of each parameter.

### Redistribution Statement

- Since these are functionally extinct species and federally listed, the GPS locations have been removed from analysis and generalized to `Site 1` and `Site 2`

  - Field data included with permission and should be redistributed or cited without contacting the author

- Individual plant images are also not included.

### Repository Structure

````         
```r
  README.md
  app.R
  Data/
    PalikeaMasterSheet.csv
    PalehuaRainfall.csv
    mintydictionary.csv
  www/
    PhyKaa_Plant.png
    PhyMol_Plant.png
    palikea.png
  Scripts/
    PalikeaApp.R
```
````

### Research Questions

1.  How does survivorship differ between species and treatments over the monitoring periods?
2.  How do `height` and `leaf count` change distributions among surviving plants differ between:
    1.  Species
    2.  Inoculum
    3.  Treatment frequency
3.  Using the data from the closest weather station at Pālehua (\~1 km away from outplanting sites), how does the severe weather track with survival?

### Processing Data

- All processing occurs at run time in `app.R` without intermediate files or scripts, so `Data` holds raw files only.

### Figures and App Features

- The Palikea Mint App allows users to select and compare between species among the parameters of interest.

- One glance the climate chart with the survivorship overlay will demonstrate the obvious: *P. kaalaensis* has struggled during the heavy storms (Kona Lows + summer hurricanes), many have died due to wash out.

- Figures allow users to interpret how even the surviving *P. kaalaensis* are struggling, with lower leaf counts and plant heights (notice how the axes and violins are warped due to low sample size).

  - NOTE: `geom_violin` was used since committee members specifically requested for distribution visualization. However *P. kaalaensis* has low survivorship, with some group treatments missing, causing some odd visuals.

### Extension of Class Material

- Species selection uses clickable (and hand drawn!) illustrations via `actionLink()` wrapping `img()`, with three-state `reactiveVal()` (either species, or both), rather than dropdown.

- Facet structure itself is reactive, `facet_grid()` is returned from a `reactive()` and added to the plot (layout changes according to user selection).

- Static assets registered with `addResourcePath()`, app runs independently of the working directory, including on Connect Cloud.

### Challenges, Feedback, and Future Directions

- `Growth` and `Leaf Count` figures describe **survivors only**

  - A plant that dies has no subsequent measurement

  - Because survival differs, the surviving *P. kaalaensis* are not a representative sample of all out planted individuals.

  - The figures thereby *understate* species performance

- Where a treatment group holds fewer than three surviving plants, the violin is estimating a density from almost nothing.

  - Overlaying the individual points would make the sample size visible rather than implied, could be could adjustment for future visualizations.

- `geom_col` was originally proposed, but maybe raw `geom_jitter` would be best representation of variance and distribution without generalizing from small sample size?

  - Also, *P. mollis* figures could implement statistical tests to parse if there are any significant differences between the other variables.

  - Tests could not be conducted in the same manner for *P. kaalaensis*, interpretations would be descriptive rather than inferential.

### Workflow

1.  Libraries

````         
```r
install.packages(c("shiny", "tidyverse", "here", "scales", "bslib", "zoo", "shinyjs", "remotes"))

remotes::install_github("jbgb13/peRReo")   
# colour palettes, not on CRAN
```
````

2.  Running the App

- Open `app.R` and click `Run App`

3.  Order of Operations

`app.R` is self contained, reads both data files, derives baseline and growth tables. Figures are built at when run, no intermediate scripts that need to be ran or parsed beforehand.

4.  Paths

All paths are relative and are to be resolved by the user with `here()` from the repository root. Static images are registered with `addResourcePath()`, the app runs regardless of working directory.

### App Deployment

```         
rsconnect::deployApp(
  appDir   = here::here(),
  appFiles = c("app.R", "Data", "www"),
  appTitle = "Palikea Mint App"
)
```
