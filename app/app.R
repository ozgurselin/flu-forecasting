#Selin Ozgur December 2026
# This script is for creating the dashboard app for flu season predictions
#Each week, rerun the Rmd, which pulls new data from CDC, refits, and resaves. Then press Publish in RStudio again.
library(shiny)
library(bslib)
library(ggplot2)
library(tsibble)
library(dplyr)
library(lubridate)

ili_ts    <- readRDS("data/ili_ts.rds")
pts_all   <- readRDS("data/pts_all.rds")
fc_future <- readRDS("data/fc_future.rds")

# ---------- Colour palette (one place to change everything) ----------
purple_dark  <- "#3B1F5C"   # header
purple_main  <- "#5B2C83"   # main accent
purple_soft  <- "#A58BC4"   # secondary accent
purple_tint  <- "#F5F0FA"   # very light background
accent_pink  <- "#D6336C"   # highlight colour that pops against purple

model_colours <- c(
  arima_f        = purple_main,
  ensemble       = accent_pink,
  stl_ets        = "#2A9D8F",
  stl_ets_damped = "#E9A23B",
  snaive         = "#9E9E9E"
)

theme_flu <- function() {
  theme_minimal(base_size = 14) +
    theme(
      plot.title       = element_text(face = "bold", size = 17, colour = purple_dark),
      plot.subtitle    = element_text(colour = "grey45"),
      axis.title       = element_text(colour = "grey30"),
      panel.grid.minor = element_blank(),
      legend.position  = "bottom"
    )
}

# ---------- App theme ----------
app_theme <- bs_theme(
  bootswatch   = "flatly",
  primary      = purple_main,
  secondary    = purple_soft,
  base_font    = font_google("Inter"),
  heading_font = font_google("Poppins")
) |>
  bs_add_rules(sprintf("
    .navbar-brand { font-size: 1.6rem; font-weight: 700; letter-spacing: 0.5px; margin-right: 2rem; }

    /* Never fold the tabs into a menu, at any window width */
    .navbar-toggler { display: none !important; }
    .navbar-collapse { display: flex !important; flex-basis: auto !important; }
    .navbar-nav { flex-direction: row !important; gap: 1.5rem; }

    /* Tab text: soft white, active tab bright white with a lavender underline */
    .navbar .nav-link {
      font-size: 1.1rem; font-weight: 500; white-space: nowrap;
      color: rgba(255,255,255,0.75) !important;
      border: none !important; background: transparent !important;
    }
    .navbar .nav-link:hover { color: #FFFFFF !important; }
    .navbar .nav-link.active {
      color: #FFFFFF !important;
      border-bottom: 3px solid %s !important;
    }

    .card-header {
      font-family: 'Poppins', sans-serif;
      font-size: 1.3rem; font-weight: 600;
      color: %s; background-color: %s;
      border-bottom: 3px solid %s;
    }
    .card { border-radius: 12px; box-shadow: 0 2px 8px rgba(59,31,92,0.08); }
    .control-label { font-weight: 600; color: %s; }
  ", purple_soft, purple_dark, purple_tint, purple_main, purple_dark))

# ---------- Data prep (done once, when the app starts) ----------
ili_season <- ili_ts |>
  as_tibble() |>
  mutate(
    yr = epiyear(as.Date(week)),
    wk = epiweek(as.Date(week)),
    season = ifelse(wk >= 40, paste0(yr, "-", yr + 1), paste0(yr - 1, "-", yr)),
    season_week = ifelse(wk >= 40, wk - 39, wk + 13)
  )

season_list <- sort(unique(ili_season$season), decreasing = TRUE)

test <- ili_ts |>
  as_tibble() |>
  filter(week >= yearweek("2025 W40", week_start = 7),
         week <  yearweek("2026 W40", week_start = 7))

bt <- pts_all |> inner_join(test, by = "week")
model_list <- sort(unique(pts_all$.model))

last_week   <- max(ili_ts$week)
last_value  <- ili_ts$wili[ili_ts$week == last_week]
recent      <- ili_ts |> as_tibble() |> filter(week > last_week - 30)
future_list <- sort(unique(fc_future$.model))

# ---------- UI ----------
ui <- page_navbar(
  title = "US Flu Forecasts",
  theme = app_theme,
  navbar_options = navbar_options(
    bg = purple_dark,
    theme = "dark"
  ),
  
  nav_panel("Explore",
            layout_sidebar(
              sidebar = sidebar(
                bg = purple_tint,
                sliderInput("years", "Years to show",
                            min = 2003, max = 2026,
                            value = c(2015, 2026), sep = ""),
                selectInput("season", "Season to highlight",
                            choices = season_list, selected = season_list[1]),
                helpText("Weighted ILI is the percentage of doctor visits for",
                         "flu-like illness, weighted by state population.")
              ),
              layout_columns(
                value_box(title = "Latest week", value = format(last_week),
                          theme = value_box_theme(bg = purple_main, fg = "white")),
                value_box(title = "Latest weighted ILI",
                          value = paste0(round(last_value, 2), "%"),
                          theme = value_box_theme(bg = purple_soft, fg = "white"))
              ),
              card(card_header("Weekly flu activity"),
                   plotOutput("p_history")),
              card(card_header("Each season compared"),
                   plotOutput("p_seasons", height = "480px"))
            )
  ),
  
  nav_panel("Backtest 2025-26",
            layout_sidebar(
              sidebar = sidebar(
                bg = purple_tint,
                radioButtons("h", "Weeks ahead",
                             choices = 1:4, selected = 1, inline = TRUE),
                checkboxGroupInput("models", "Models",
                                   choices = model_list,
                                   selected = c("arima_f", "ensemble")),
                helpText("Each model forecast the 2025-26 season week by week,",
                         "using only data available at the time.")
              ),
              card(card_header("Forecasts vs what actually happened"),
                   plotOutput("p_backtest", height = "480px")),
              card(card_header("Accuracy (lower is better)"),
                   tableOutput("t_accuracy"))
            )
  ),
  
  nav_panel("2026-27 forecast",
            layout_sidebar(
              sidebar = sidebar(
                bg = purple_tint,
                selectInput("fmodel", "Model",
                            choices = future_list, selected = "arima_f"),
                sliderInput("fh", "Weeks ahead to show",
                            min = 1, max = 12, value = 8),
                helpText(paste("Data up to week", format(last_week), "."),
                         "The shaded band is an 80% prediction interval.")
              ),
              card(card_header("Where this season is heading"),
                   plotOutput("p_future", height = "480px")),
              card(card_header("Forecast values"),
                   tableOutput("t_future"))
            )
  )
)

# ---------- Server ----------
server <- function(input, output, session) {
  
  # ---- Explore tab ----
  output$p_history <- renderPlot({
    ili_ts |>
      filter(year(as.Date(week)) >= input$years[1],
             year(as.Date(week)) <= input$years[2]) |>
      ggplot(aes(week, wili)) +
      geom_area(fill = purple_soft, alpha = 0.25) +
      geom_line(colour = purple_main, linewidth = 0.9) +
      labs(x = NULL, y = "Weighted ILI (%)") +
      theme_flu()
  })
  
  output$p_seasons <- renderPlot({
    chosen <- ili_season |> filter(season == input$season)
    
    ggplot(ili_season, aes(season_week, wili, group = season)) +
      geom_line(colour = "grey82") +
      geom_line(data = chosen, colour = accent_pink, linewidth = 1.5) +
      labs(x = "Week of season (1 = early October)",
           y = "Weighted ILI (%)",
           title = paste("Season", input$season),
           subtitle = "Highlighted in pink; all other seasons in grey") +
      theme_flu()
  })
  
  # ---- Backtest tab ----
  bt_selected <- reactive({
    bt |> filter(h == as.integer(input$h), .model %in% input$models)
  })
  
  output$p_backtest <- renderPlot({
    ggplot(bt_selected(), aes(week, .mean, colour = .model)) +
      geom_line(data = test, aes(week, wili),
                colour = "black", linewidth = 1.1, inherit.aes = FALSE) +
      geom_line(linewidth = 0.9) +
      scale_colour_manual(values = model_colours) +
      labs(x = NULL, y = "Weighted ILI (%)", colour = NULL,
           title = paste(input$h, "week(s) ahead"),
           subtitle = "Black line = actual") +
      theme_flu()
  })
  
  output$t_accuracy <- renderTable({
    bt_selected() |>
      group_by(Model = .model) |>
      summarise(RMSE = sqrt(mean((wili - .mean)^2)),
                MAE  = mean(abs(wili - .mean)),
                `MAPE (%)` = mean(abs((wili - .mean) / wili)) * 100) |>
      arrange(RMSE)
  }, digits = 3, striped = TRUE, hover = TRUE, width = "100%")
  
  # ---- Forecast tab ----
  fc_selected <- reactive({
    fc_future |>
      filter(.model == input$fmodel) |>
      arrange(week) |>
      slice_head(n = input$fh)
  })
  
  output$p_future <- renderPlot({
    start_pt <- tibble(week = last_week, .mean = last_value,
                       lo80 = last_value, hi80 = last_value)
    fc_plot  <- bind_rows(start_pt, fc_selected())
    colour   <- model_colours[[input$fmodel]]
    
    ggplot() +
      geom_ribbon(data = fc_plot, aes(week, ymin = lo80, ymax = hi80),
                  fill = colour, alpha = 0.2) +
      geom_line(data = recent, aes(week, wili),
                colour = "black", linewidth = 1) +
      geom_line(data = fc_plot, aes(week, .mean),
                colour = colour, linewidth = 1.2, linetype = "dashed") +
      geom_point(data = fc_selected(), aes(week, .mean),
                 colour = colour, size = 2.2) +
      labs(x = NULL, y = "Weighted ILI (%)",
           title = paste("Forecast:", input$fmodel),
           subtitle = "Black = observed, dashed = forecast") +
      theme_flu()
  })
  
  output$t_future <- renderTable({
    fc_selected() |>
      transmute(Week = format(week),
                Forecast = .mean,
                `Low (10%)` = lo80,
                `High (90%)` = hi80)
  }, digits = 2, striped = TRUE, hover = TRUE, width = "100%")
}

shinyApp(ui, server)
#use this in the dashboard to run this app
#runApp("~/Desktop/flu_dashboard")