# =============================================================================
################# Mana Kapana - Palikea Mint Outplant App ####################
# =============================================================================

# The user picks a species by clicking figure, and every visual responds.

# Data: PalikeaMasterSheet.csv (field monitoring) 
#       PalehuaRainfall.csv (HCDP gauge, daily rainfall)

# Three visits to date: 
#               1. Outplant (2026-03-10)
#               2. Quarter 1 (2026-06-08)
#               3. Quarter 2 (2026-09-17)
# =============================================================================

#### Load Libraries ####

library(shiny)
library(tidyverse)
library(here)
library(scales)
library(peRReo)
library(bslib)
library(knitr)
library(kableExtra)

# =============================================================================
#### Load Data ####


Palikea_Raw <- read_csv(
  here("Data", "PalikeaMasterSheet.csv"),
  na = c("", "NA"), # blank cells and literal "NA" both become NA
  show_col_types = FALSE
)

# Factor levels are set explicitly:
  # 1. Control
  # 2. Isolate
  # 3. Mixed
# Levels for timepoints function similarly:
  # 1. Outplant
  # 2. Quarter 1
  # 3. Quarter 2

Field_Data <- Palikea_Raw |>
  transmute(
    sample_id = SampleID, # constant across visits
    plant_id = PlantID,
    block = factor(Block),
    genotype = factor(
      Genotype,
      levels = c("PhyKaa", "PhyMol")),
    inocula = factor(
      Inocula,
      levels = c("control", "isolate", "mixed")),
    frequency = factor(
      Frequency,
      levels = c("single", "quarterly")),
    site = factor(
      Site,
      levels = c("Site 1", "Site 2")),
    timepoint_num = as.integer(Timepoint),
    # timepoint_num for arithmetic and filtering (> 0)
    # timepoint for labeling figures
    timepoint = factor(
      timepoint_num,
      levels = c(0, 1, 2),
      labels = c(
        "Outplant",
        "Quarter 1",
        "Quarter 2")),
    alive_dead = factor(
      `Alive/Dead`,
      levels = c("Alive", "Dead")),
    alive = alive_dead == "Alive",
    height = as.numeric(`Height (cm)`),
    leafcount = as.numeric(LeafCount),
    treatment = interaction(
      inocula, 
      frequency,
      sep = "+",
      drop = TRUE)) |> # drop = TRUE omits combinations never planted
  arrange(plant_id, timepoint_num)


# =============================================================================
#### Baseline measurements, one row per plant ####


Baseline <- Field_Data |>
  filter(timepoint_num == 0) |>
  select(plant_id,
         baseline_height    = height,
         baseline_leafcount = leafcount)

# Growth = measurement minus that plant's own starting value 
# Only surviving plants have post-outplant measurements 

Change_Data <- Field_Data |>
  filter(timepoint_num > 0, alive) |>
  left_join(Baseline, by = "plant_id") |>
  mutate(
    height_change = height - baseline_height,
    leaf_change   = leafcount - baseline_leafcount
  )

# Two columns only: date, value (mm)
Palehua <- read_csv(
  here("Data", "PalehuaRainfall.csv"),
  na = c("", "NA"),
  show_col_types = FALSE) |>
  
  transmute(
    date = as.Date(date),
    precipitation_mm = as.numeric(value)) |>
  arrange(date) |>
  mutate(
    precipitation_7day_mm = zoo::rollapply(
      precipitation_mm,
      width = 7,
      FUN = sum,
      fill = NA_real_,
      align = "right", # each value summarises the 7 days up TO it
      partial = TRUE,  # keeps the first six days instead of dropping them
      na.rm = TRUE),
    # Mean daily rate, not the sum
    # 184 mm day in the record a rolling sum would flatten every bar
    precipitation_7day_mean = precipitation_7day_mm / 7)

# =============================================================================
#### Monitoring dates ####


MonitoringDates <- tibble::tribble(
  ~timepoint,  ~monitoring_date,
  "Outplant",  as.Date("2026-03-10"),
  "Quarter 1", as.Date("2026-06-08"),
  "Quarter 2", as.Date("2026-09-17"))

study_start <- min(MonitoringDates$monitoring_date)
study_end   <- max(MonitoringDates$monitoring_date)

# Trimmed to the study window plus six weeks
# Figure shows the conditions plants arrived into rather than everything
Palehua_Study <- Palehua |>
  filter(date >= study_start - 42,       # six weeks of lead-in
         date <= study_end + 14)

# Survival at each visit, across ALL plants
SurvivalTimeline <- Field_Data |>
  left_join(MonitoringDates, by = "timepoint") |>
  filter(!is.na(monitoring_date)) |>
  group_by(monitoring_date, timepoint) |>
  summarise(
    n = n(),
    alive_n = sum(alive, na.rm = TRUE),
    survival = alive_n / n,
    .groups = "drop") |>
  arrange(monitoring_date)

# Survival runs 0-1 and rainfall runs 0-184
# Survival is rescaled onto the rainfall axis
# Secondary axis divides it back out for the labels
rain_axis_max <- max(Palehua_Study$precipitation_mm, na.rm = TRUE)

SurvivalTimeline <- SurvivalTimeline |>
  mutate(survival_scaled = survival * rain_axis_max)

# =============================================================================
#### Palette and labels ####


genotype_cols <- setNames(
  as.character(peRReo::latin_palette("karolg", n = 5)
  )[c(1, 3)],
  c("PhyKaa", "PhyMol")
)

inocula_cols <- setNames(
  as.character(peRReo::latin_palette("karolg", n = 3)),
  c("control", "isolate", "mixed")
)

species_label <- c(
  PhyKaa = "Phyllostegia kaalaensis",
  PhyMol = "Phyllostegia mollis"
)

# =============================================================================
#### UI for application ####
#
# Every inputId creates a value the server reads as input$<id>.
# Every *Output() reserves a space the server fills via output$<id>.
# The halves are connected by NAME (must match)
#
# The species picker is two clickable drawings
# actionLink() wraps an <img> tag --> one image, one control


ui <- fluidPage(
  
   theme = bs_theme(bootswatch = "morph"),

    # Application title
    titlePanel("Mana Kāpana, the Palikea Mint App"),

    # SIDEBAR with a slider input for number of bins 
    sidebarLayout(
        
      sidebarPanel(
        width = 3,
        
        h4("Choose a mint, any mint!"),
        p(em("Click a drawing"), style = "color: grey; font-size: 0.9em"),
        
        # Pick between the drawings I made!
        
        div(
          style = "text-align: center;",
          actionLink(
            inputId = "pick_kaa",
            label = img(
              src = "PhyKaa_Plant.png", width = "80%",
              alt = "Phyllostegia kaalaensis")
            ),
            p(em("P. kaalaensis"), style = "margin-top: 4px;")
          ),
          
          div(
            style = "text-align: center;",
            actionLink(
              inputId = "pick_mol",
              label = img(
                src = "PhyMol_Plant.png", width = "80%",
                alt = "Phyllostegia mollis")
              ),
            p(em("P. mollis"), style = "margin-top: 4px;")
            ),
        
        div(
          style = "text-align: center;",
          actionLink(
            inputId = "pick_both",
            label = "Compare both species",
            style = "font-weight: bold;"
          )
        ),
        
      hr(),
        
        # Both for simultaneous comparison 
        div(
          style = "text-align: center;",
          actionLink(
            inputId = "pick_palikea",
            label = img(
              src = "palikea.png", width = "100%",
              alt = "Palikea Gulch, Outplant Site"
            )
        ),
        
        p(em("Palikea climate"), 
          style = "margin-top: 4px;")
        )
        ),

      # MAIN PANEL 
      mainPanel(
        width = 9,
        
        uiOutput("species_header"),
        
        # 3 apply to every tab, so they sit ABOVE
        # column() total = 12 = 3 + 4 + 5
        div(
          
          fluidRow(
            column(3,
                   checkboxGroupInput(
                     inputId = "timepoints",
                     label = "Monitoring period",
                     # Outplant not option, survival 100% by default
                     choices = c("Quarter 1", "Quarter 2"),
                     selected = c("Quarter 1", "Quarter 2"),
                     inline = TRUE) # Horizontal list
                   ),
            
            column(4,
                   checkboxGroupInput(
                     inputId = "freq",
                     label = "Inoculation frequency",
                     # Choices read from factor levels
                     choices = levels(Field_Data$frequency),
                     selected = levels(Field_Data$frequency),
                     inline = TRUE)
                   ),
            
            column(5,
                   checkboxGroupInput(
                     inputId = "sites",
                     label = "Site",
                     choices = levels(Field_Data$site),
                     selected = levels(Field_Data$site),
                     inline = TRUE)
            )
          )
      ),
        
        tabsetPanel(
          id = "main_tabs", # needed so updateTabsetPanel can target it
          selected = "Summary Table", # Default tab
          tabPanel("Survival", plotOutput("survival_plot", height = "500px")),
          tabPanel("Growth", plotOutput("growth_plot", height = "500px")),
          tabPanel("Leaf Count", plotOutput("leaf_plot", height = "500px")),
          tabPanel("Rainfall", plotOutput("rain_plot", height = "500px")),
          tabPanel("Summary Table", tableOutput("summary_table"))
          
      )
    )
  )
)

# =============================================================================
#### SERVER ####


server <- function(input, output, session) {
  
  # Defaults to PhyKaa to app generates something before selection
  selected_species <- reactiveVal("PhyKaa")
  
  # observeEvent() runs for its side effect rather than returning a value
  # Click increments that actionLink's counter
  observeEvent(input$pick_kaa, { selected_species("PhyKaa") })
  observeEvent(input$pick_mol, { selected_species("PhyMol") })
  observeEvent(input$pick_both, { selected_species("Both")})
  observeEvent(input$pick_palikea, {
    updateTabsetPanel(session, "main_tabs", selected = "Rainfall")
  })

# Reactive rendering 
# One reactive feeding several outputs
# Reactives are CALLED with parentheses --> species_data(), not species_data

species_data <- reactive({
  req(input$sites, 
      input$freq,
      input$timepoints)
  
  d <- Field_Data |>
    filter(site %in% input$sites, # %in%, because inputs are vectors
           frequency %in% input$freq,
           timepoint %in% c("Outplant", input$timepoints))
  
  # Only narrow to one species when one is chosen
  if (selected_species() != "Both") {
    d <- d |>
      filter(genotype == selected_species())
  }
  d # dis what the reactive returns
})

species_change <- reactive({
  req(input$sites, 
      input$freq,
      input$timepoints)
  
# Change_Data was already filtered to timepoint_num > 0
  d <- Change_Data |>
    filter(site %in% input$sites,
           frequency %in% input$freq,
           timepoint %in% input$timepoints)
  
  if (selected_species() != "Both") {
    d <- d |> filter(genotype == selected_species())
  }
  d
})

# Reactive layout
# facet_grid() returns a ggplot object, so it can be stored in a reactive
# Added to a plot like any other layer, panel changes with selection
facet_spec <- reactive({
  if (selected_species() == "Both") {
    facet_grid(genotype ~ site,
               scales = "free_y")      # species on rows, so they're comparable
  } else {
    facet_grid(frequency ~ site,
               scales = "free_y")     # one species: frequency is the interesting split
  }
})

# Reads correctly in all three selections, so every title can use it
title_species <- reactive({
  if (selected_species() == "Both") "Both Species"
  else species_label[[selected_species()]]
})

# Header, informs user what panel they're looking at
output$species_header <- renderUI({
  if (selected_species() == "Both") {
    h3("Phyllostegia kaalaensis ", em("and"), " Phyllostegia mollis")
  } else {
    h3(em(species_label[[selected_species()]]))
  }
})

#### OUTPUT 1 = SURVIVAL ####
# Which plants survived?
#
# renderPlot() is reactive: Shiny sees species_data() and input$timepoints
output$survival_plot <- renderPlot({
  
  survival_summary <- species_data() |>
    filter(timepoint != "Outplant") |> # Survival here is 100%
    group_by(
      timepoint,
      site,
      genotype,
      inocula,
      frequency 
    ) |>
    summarise(
      n = n(),
      alive_n = sum(alive),
      survival = alive_n / n,
      .groups = "drop"
    )
  
  # Here in case selection has no individuals that match selection
  validate(need(nrow(survival_summary) > 0,
                "No plants match site and frequency selection."))
  
  ggplot(
    survival_summary,
    aes(
      x = timepoint,
      y = survival,
      fill = inocula)) +
    geom_col(position = position_dodge(width = 0.85), 
             width = 0.75) +
    facet_spec() +
    scale_fill_manual(values = inocula_cols,
                      drop = FALSE,
                      guide = "none") +
    scale_y_continuous(
      labels = percent_format(accuracy = 1),
      limits = c(0, 1.12),
      breaks = seq(0, 1, 0.25)) +
    labs(
      title = paste0("Survival of ", 
                     title_species()),
      x = "Time point",
      y = "Survival",
      subtitle = paste("Monitoring periods shown:",
                       paste(input$timepoints,
                             collapse = ", ")),
      x = "Inoculum",
      y = "Survival",
      fill = "Inoculum") +
    theme_gray() +
    theme(
      plot.title = element_text(size = 18))
})

#### OUTPUT 2 = GROWTH ####
# Among survivors, which grew the most?

  output$growth_plot <- renderPlot ({
  
  validate(need(nrow(species_change()) > 0,
                "No surviving plants with paired height measurements."))
  
  ggplot(
    species_change(),
    aes(
      x = timepoint,
      y = height_change,
      fill = inocula,
      color = inocula)) +
  # Reference line separating growth from dieback
    geom_hline(yintercept = 0,
               linetype = "dashed",
               color = "grey67") +
    geom_violin(
      aes(
        group = interaction(timepoint, inocula)),
      position = position_dodge(width = 1,
                                preserve = "single"),
      width = 0.8,
      trim = FALSE,
      alpha = 0.5,
      linewidth = 0.8) +
  # Boxplot on top of the violin: the violin shows the shape
  # Box shows median and quartiles the shape is drawn from
    geom_boxplot(
      aes(
        group = interaction(timepoint, inocula)
      ),
      position = position_dodge(width = 1,
                                preserve = "single"),
      color = "black",
      width = 0.12,
      outlier.shape = NA, # outliers are already in the violin
      alpha = 0.65,
      linewidth = 0.4,
      show.legend = FALSE
    ) +
    facet_spec() +
    scale_fill_manual(
      values = inocula_cols,
      drop = FALSE) +
    scale_color_manual(
      values = inocula_cols,
      drop = FALSE) +
    labs(
      title = paste0("Height Change Distribution Among Surviving ",
                     title_species()),
      x = "Time point",
      y = "Height (cm)",
      fill = "Inoculum",
      color = "Inoculum") +
    theme_gray()
})
  
#### OUTPUT 3 = LEAF COUNTS ####
# Among survivors, which grew the most leaves? 
# Structurally identical to Output 2 with leaf_change substituted

  output$leaf_plot <- renderPlot ({
  
  validate(need(nrow(species_change()) > 0,
                "No surviving plants with paired count measurements."))
    ggplot(
    species_change(),
    aes(
      x = timepoint,
      y = leaf_change,
      fill = inocula,
      color = inocula,
    )
  ) +
      geom_hline(yintercept = 0,
                 linetype = "dashed",
                 color = "grey67") +
    geom_violin(
      aes(
        group = interaction(timepoint, inocula)),
      position = position_dodge(width = 1,
                                preserve = "single"),
      width = 0.8,
      trim = FALSE,
      alpha = 0.5,
      linewidth = 0.8) +
    geom_boxplot(
      aes(
        group = interaction(timepoint, inocula)),
      position = position_dodge(width = 1, preserve = "single"),
      color = "black",
      width = 0.12,
      outlier.shape = NA,
      alpha = 0.65,
      linewidth = 0.4,
      show.legend = FALSE
    ) +
    facet_spec() +
    scale_fill_manual(
      values = inocula_cols,
      drop = FALSE
    ) +
    scale_color_manual(
      values = inocula_cols,
      drop = FALSE
    ) +
    labs(
      title = paste0("Leaf Count Distribution Among Surviving ",
                     title_species()),
      x = "Time point",
      y = "Leaf Count",
      fill = "Inoculum",
      color = "Inoculum"
    ) +
    theme_grey()
    
})

#### OUTPUT 4 = RAINFALL ####
# Weather was the same for every plant across both sites
# Figure unaltered when the user changes species or site

  output$rain_plot <- renderPlot({
    
    ggplot(
      Palehua_Study,
      aes(x = date)) +
      geom_col(
        aes(y = precipitation_mm),
        width = 1,
        fill = "#5FBDE6",
        color = NA,
        alpha = 0.8) +
      geom_line(
        aes(y = precipitation_7day_mean),
        color = "#3F9250",
        linewidth = 0.8) +
      geom_vline(
        data = MonitoringDates,
        aes(xintercept = monitoring_date),
        linetype = "dashed",
        color = "grey30",
        linewidth = 0.5) +
      # Survival, rescaled onto the rainfall axis
      # Layer uses a different data frame with different column names
      geom_line(
        data = SurvivalTimeline,
        aes(x = monitoring_date, y = survival_scaled, group = 1),
        inherit.aes = FALSE,
        color = "#8B1E3F",
        linewidth = 1.0) +
      geom_point(
        data = SurvivalTimeline,
        aes(x = monitoring_date, y = survival_scaled, group = 1),
        inherit.aes = FALSE,
        shape = 21,
        size = 3.8,
        stroke = 1.2,
        color = "#8B1E3F",
        fill = "white") +
      geom_label(
        data = SurvivalTimeline,
        aes(
          x = monitoring_date,
          y = survival_scaled,
          label = paste0(
            alive_n, "/", n, " alive\n",
            scales::percent(survival, accuracy = 1))),
        inherit.aes = FALSE,
        color = "#8B1E3F",
        fill = "white",
        vjust = -0.7,
        size = 2.4,
        label.size = 0.2) +
      scale_x_date(
        date_breaks = "1 month",
        date_labels = "%b %Y",
        expand = expansion(mult = c(0.01, 0.03))) +
      scale_y_continuous(
        name = "Daily rainfall (mm)",
        limits = c(-rain_axis_max * 0.025, rain_axis_max * 1.15),
        breaks = scales::pretty_breaks(n = 6),
      # The secondary axis divides the scaling back out
      # Right labels read as percentages again
        sec.axis = sec_axis(
          ~ . / rain_axis_max,
          name = "Plant survival",
          labels = scales::label_percent(accuracy = 1),
          breaks = seq(0, 1, 0.25))) +
      labs(
        title = "Rainfall and Plant Survival at Pālehua",
        subtitle = "Daily rainfall from the Pālehua gauge; survival at each monitoring visit",
        caption = "Source: Hawai‘i Climate Data Portal (HCDP)",
        x = NULL) +
      theme_gray(base_size = 12) +
      theme(
        axis.text.x = element_text(angle = 45, hjust = 1),
        # The right axis is coloured to match its line
        axis.title.y.right = element_text(color = "#8B1E3F", face = "bold"),
        axis.text.y.right = element_text(color = "#8B1E3F"))
  })
  
  
#### OUTPUT 5 = SUMMARY TABLE ####
# The numbers behind the figures, so a reader can check any bar
  
output$summary_table <- renderTable({
  
  species_data() |>
    filter(timepoint != "Outplant") |>
    group_by(
      timepoint,
      site,
      genotype,
      inocula,
      frequency 
    ) |>
    summarise(
      n = n(),
      alive_n = sum(alive),
      survival = alive_n / n,
  # height[alive] subsets to survivors before averaging
  # Dead plants have NA height, na.rm would not distinguish dead from NA
      mean_height = mean(height[alive], na.rm = TRUE),
      mean_leaf_count = mean(leafcount[alive], na.rm = TRUE),
      .groups = "drop"
    ) |>
    mutate(
      survival = percent(survival, accuracy = 1)) |>
    rename(
      "Time point" = timepoint,
      "Site" = site,
      "Species" = genotype,
      "Inoculum" = inocula,
      "Frequency" = frequency,
      "Outplanted" = n,
      "Alive" = alive_n,
      "Survival" = survival,
      "Mean height (cm)" = mean_height,
      "Mean Leaf Count" = mean_leaf_count
    )
}, digits = 1)

}

# Run the application! Please work! 

shinyApp(ui = ui, server = server)
