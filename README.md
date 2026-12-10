---
title: "README"
author: "Selin Ozgur"
date: "2026-12-10"
output: html_document
---

```{r setup, include=FALSE}
knitr::opts_chunk$set(echo = TRUE)
```


# Forecasting US Flu Activity with Classical Time Series Models

An analysis and interactive dashboard that forecasts weekly US influenza-like
illness (ILI) using classical time series methods in R.

**Live dashboard:** [http://selin-ozgur.shinyapps.io/flu_dashboard]

![Dashboard] (app_screenshot.png)
## What's inside

- **Data:** CDC ILINet national weighted ILI, the weekly percentage of doctor
  visits for flu-like illness, 2003 to present. Pulled with the `epidatr` package.
- **Models:** seasonal naive (baseline), STL + ETS, STL + damped ETS,
  ARIMA with Fourier terms, and an equal-weight ensemble.
- **Evaluation:** rolling-origin backtest on the 2025-26 season at 1 to 4 week
  horizons, scored with RMSE, MAE and MAPE.
- **Dashboard:** a Shiny app to explore past seasons, compare backtest
  accuracy, and view the current season's 12-week forecast with 80% intervals.

## Key results (2025-26 backtest)

| Horizon | Best model | RMSE |
|---------|-----------|------|
| 1 week  | Ensemble  | 0.458 |
| 2 weeks | Ensemble  | 0.883 |
| 3 weeks | ARIMA + Fourier | 1.15 |
| 4 weeks | Seasonal naive  | 1.17 |

All models beat the seasonal naive baseline at short horizons. At 4 weeks
ahead, none of them reliably anticipated the sharp seasonal peak.

## Project structure

```
flu-forecasting/
├── analysis/   R Markdown report: data, models, backtest, forecast
├── app/        Shiny dashboard (app.R) and the data files it reads
└── renv.lock   Exact package versions used
```

## How to run it

1. Install [R](https://cran.r-project.org/) (4.6 or newer) and
   [RStudio](https://posit.co/download/rstudio-desktop/).
2. Download or clone this repo and open `flu-forecasting.Rproj`.
3. Install the exact package versions:
   ```r
   renv::restore()
   ```
4. Launch the dashboard:
   ```r
   shiny::runApp("app", launch.browser = TRUE)
   ```

The dashboard runs from the saved data in `app/data/`, so no internet is needed.

### Updating with new data

Knit or run all of `analysis/FinalProject_SelinOzgur.Rmd`. It downloads the latest CDC
weeks, refits the models, and overwrites the files in `app/data/`. This takes
a few minutes because of the rolling backtest.

## Author

[Selin Ozgur, PhD], [December 2026]
