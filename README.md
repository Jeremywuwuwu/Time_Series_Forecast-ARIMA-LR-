# Walmart Weekly Sales: ARIMA Forecasting and Holiday Effects in R

## Overview
This project forecasts total weekly sales for 45 Walmart stores and tests which holidays actually move sales.

- **The ARIMA model beats a simple baseline.** On 26 weeks it had never seen, its average error was **2.0%**, against 2.5% for repeating last year's sales.
- **The dataset's holiday flag misses the biggest sales week of the year.** Store sales rise about **61%** in the week before Christmas, but that week is not flagged as a holiday.

## Dataset
6,435 store-weeks: 45 stores over 143 weeks, from February 5, 2010 to October 26, 2012.

| Column | Description |
|---|---|
| `Store` | Store number, 1 to 45 |
| `Date` | Week ending date |
| `Weekly_Sales` | Sales for that store that week |
| `Holiday_Flag` | 1 if the week contains a listed holiday, otherwise 0 |
| `Temperature`, `Fuel_Price`, `CPI`, `Unemployment` | Regional conditions, not used here |

## Part 1: Forecasting Weekly Sales

Sales were added up across all stores into one weekly series. The last 26 weeks were held out, and `auto.arima()` was fit on the first 117. It chose ARIMA(1,1,1)(0,1,0)[52], which builds on sales from the same week one year earlier.

![Forecast vs actual sales on held-out weeks](holdout_forecast.png)

| Model | RMSE | MAE | MAPE |
|---|---|---|---|
| **ARIMA** | **$1.14M** | **$0.95M** | **2.02%** |
| Same week last year (baseline) | $1.46M | $1.18M | 2.50% |

ARIMA lowered the RMSE by 22% compared with the baseline. A Ljung-Box test found no leftover pattern in the model's errors (p = 0.53).

The model was then refit on all 143 weeks to forecast the next 52.

![52 week sales forecast](Time_Series_Forecast.png)

## Part 2: Does the Holiday Flag Explain Sales?

An ANOVA found a statistically significant difference between flagged and unflagged weeks (F = 8.77, p = 0.003), but the flag explains only **0.14%** of the variation in sales. The highest selling weeks show why:

| Week | Total sales | Flagged as a holiday? |
|---|---|---|
| December 24, 2010 | $80.9M | **No** |
| December 23, 2011 | $77.0M | **No** |
| November 25, 2011 | $66.6M | Yes |
| November 26, 2010 | $65.8M | Yes |

The flag marks the week that ends *after* Christmas, once the shopping rush is over.

## Part 3: A Better Holiday Variable

I replaced the single flag with a separate label for each holiday and added the week before Christmas. A regression on log sales then compared each store with its own regular weeks, so that large and small stores could be compared fairly.

![Change in weekly sales by holiday](holiday_effects.png)

| Week | Change in store sales | In the original flag? |
|---|---|---|
| Week before Christmas | **+61.0%** | No |
| Thanksgiving | +38.4% | Yes |
| Super Bowl | +4.5% | Yes |
| Labor Day | +1.6% | Yes |
| Week after Christmas | -6.8% | Yes |

After accounting for store size, the original flag explains **1.7%** of the remaining variation in sales. The new labels explain **31.2%**.

## Conclusion
ARIMA gives a useful improvement over repeating last year's sales. For planning stock and staff, the holiday flag should not be used as it is: it treats Thanksgiving and Labor Day as equal, and leaves out the busiest week of the year.

## Limitations
- **The test period has no major holiday rush.** It runs from May to October 2012, so the 2.0% error does not show how well the model predicts Thanksgiving or Christmas.
- **There are only two years of holiday seasons.** Each holiday effect rests on two or three dates, so the percentages are estimates, not precise values.
- **The holiday labels were created after looking at the data.** They describe this dataset well, but should be tested on another year.
- **The prediction intervals are wide.** All 26 held-out weeks fell inside the 80% interval, so the model overstates its uncertainty for ordinary weeks.

## How to Run
Install the packages, then run the script from the repository folder:

```r
install.packages(c("tidyverse", "forecast"))
source("Time_Series_Forecasting.R")
```

## Repository Structure

| File | Contents |
|---|---|
| `Time_Series_Forecasting.R` | Full analysis: forecast, holdout test, ANOVA, and holiday regression |
| `Walmart_Sales.csv` | Source data |
| `holdout_forecast.png` | Forecast compared with actual sales |
| `Time_Series_Forecast.png` | 52 week forecast |
| `holiday_effects.png` | Sales change for each holiday |

## Reference
Walmart Sales Dataset. Kaggle.
