library(tidyverse)
library(forecast)

walmart <- read_csv("Walmart_Sales.csv") %>%
  mutate(Date = as.Date(Date, format = "%d-%m-%Y"))

#Part 1: Time series forecasting ------------------------------------------

#Add up all 45 stores into one weekly total
weekly_sales <- walmart %>%
  group_by(Date) %>%
  summarize(Total_Sales = sum(Weekly_Sales), Holiday_Flag = max(Holiday_Flag)) %>%
  arrange(Date)

ts_sales <- ts(weekly_sales$Total_Sales, start = c(2010, 5), frequency = 52)

#Hold out the last 26 weeks so the model is tested on weeks it has never seen
h <- 26
n <- length(ts_sales)
train <- head(ts_sales, n - h)
test <- tail(ts_sales, h)

model <- auto.arima(train)
print(model)
arima_fc <- forecast(model, h = h)

#Baseline: repeat the sales from the same week last year
snaive_fc <- snaive(train, h = h)

score <- function(name, fc) {
  error <- as.numeric(test) - as.numeric(fc$mean)
  tibble(model = name,
         RMSE = sqrt(mean(error^2)),
         MAE = mean(abs(error)),
         MAPE = mean(abs(error / as.numeric(test))) * 100)
}
results <- bind_rows(score("ARIMA", arima_fc), score("Seasonal naive", snaive_fc))
print(results)

#How often do the actual sales land inside the prediction intervals?
coverage <- colMeans(as.numeric(test) >= arima_fc$lower & as.numeric(test) <= arima_fc$upper)
print(coverage)

#Residual check: a high p value means no leftover pattern in the errors
checkresiduals(model, plot = FALSE)

holdout <- tibble(Date = tail(weekly_sales$Date, h),
                  Actual = as.numeric(test),
                  ARIMA = as.numeric(arima_fc$mean),
                  `Same week last year` = as.numeric(snaive_fc$mean)) %>%
  pivot_longer(-Date, names_to = "Series", values_to = "Sales")

p1 <- ggplot(holdout, aes(x = Date, y = Sales / 1e6, color = Series, linewidth = Series)) +
  geom_line() +
  scale_color_manual(values = c("Actual" = "black", "ARIMA" = "#2a78d6", "Same week last year" = "#eb6834")) +
  scale_linewidth_manual(values = c("Actual" = 1.1, "ARIMA" = 0.9, "Same week last year" = 0.7)) +
  labs(title = "Forecast vs actual sales on 26 held-out weeks",
       x = NULL, y = "Total weekly sales ($ millions)", color = NULL, linewidth = NULL) +
  theme_minimal(base_size = 13) +
  theme(plot.title = element_text(face = "bold"), legend.position = "top")
ggsave("holdout_forecast.png", p1, width = 9, height = 5, dpi = 150, bg = "white")

#Refit on all of the data for the final 52 week forecast
final_model <- auto.arima(ts_sales)
print(final_model)

p2 <- autoplot(forecast(final_model, h = 52)) +
  labs(title = "Walmart Weekly Sales Time Series Forecast",
       subtitle = "52 week forecast, refit on all 143 weeks",
       x = "Year", y = "Total Weekly Sales") +
  theme_minimal(base_size = 13) +
  theme(plot.title = element_text(face = "bold"))
ggsave("Time_Series_Forecast.png", p2, width = 9, height = 5, dpi = 150, bg = "white")

#Part 2: Does the holiday flag explain sales? -----------------------------

holiday_sales <- aov(Weekly_Sales ~ Holiday_Flag, data = walmart)
print(summary(holiday_sales))

#The highest selling weeks: the pre-Christmas weeks are not flagged as holidays
print(weekly_sales %>% arrange(desc(Total_Sales)) %>% head(6))

#Part 3: Build a better holiday variable ----------------------------------

#Label each holiday separately, and add the week before Christmas that the flag misses
walmart <- walmart %>%
  mutate(Week_Type = case_when(
    Date %in% as.Date(c("2010-12-24", "2011-12-23")) ~ "Week before Christmas",
    Holiday_Flag == 1 & format(Date, "%m") == "11" ~ "Thanksgiving",
    Holiday_Flag == 1 & format(Date, "%m") == "12" ~ "Week after Christmas",
    Holiday_Flag == 1 & format(Date, "%m") == "02" ~ "Super Bowl",
    Holiday_Flag == 1 & format(Date, "%m") == "09" ~ "Labor Day",
    TRUE ~ "Regular week"),
    Week_Type = relevel(factor(Week_Type), ref = "Regular week"))

#Compare each store to itself (factor(Store)), since stores are very different sizes
#Log sales turns the coefficients into percent changes
store_only <- lm(log(Weekly_Sales) ~ factor(Store), data = walmart)
flag_model <- lm(log(Weekly_Sales) ~ factor(Store) + Holiday_Flag, data = walmart)
week_model <- lm(log(Weekly_Sales) ~ factor(Store) + Week_Type, data = walmart)

#Share of the week to week variation (after store size) that each version explains
rss <- sapply(list(store_only, flag_model, week_model), function(m) sum(resid(m)^2))
print(c(original_flag = 1 - rss[2] / rss[1], new_week_type = 1 - rss[3] / rss[1]))

effects <- tibble(term = names(coef(week_model)), coef = coef(week_model)) %>%
  filter(str_starts(term, "Week_Type")) %>%
  mutate(Week_Type = str_remove(term, "Week_Type"), Pct_Change = (exp(coef) - 1) * 100) %>%
  arrange(desc(Pct_Change)) %>%
  select(Week_Type, Pct_Change)
print(effects)

p3 <- ggplot(effects, aes(x = Pct_Change, y = reorder(Week_Type, Pct_Change),
                          fill = Week_Type == "Week before Christmas")) +
  geom_col(width = 0.65) +
  geom_text(aes(label = sprintf("%+.1f%%", Pct_Change), hjust = ifelse(Pct_Change > 0, -0.15, 1.15))) +
  scale_fill_manual(values = c("grey60", "#2a78d6"), guide = "none") +
  scale_x_continuous(expand = expansion(mult = 0.15)) +
  labs(title = "The biggest sales week is not flagged as a holiday",
       subtitle = "Change in a store's weekly sales compared with its regular weeks (blue = not flagged)",
       x = "Percent change", y = NULL) +
  theme_minimal(base_size = 13) +
  theme(plot.title = element_text(face = "bold"))
ggsave("holiday_effects.png", p3, width = 9, height = 4.5, dpi = 150, bg = "white")
