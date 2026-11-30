# Generates: figures/model-comparison-weekly-sales.png
# Inputs: data/clean/train_merged_clean.rds and .rds files in models/outputs/

library(tidyverse)
library(lubridate)
library(scales)

clean_path <- file.path("data", "clean", "train_merged_clean.rds")
out_dir <- file.path("models", "outputs")

pred_files <- c(
  "Baseline (Group Avg)" = file.path(out_dir, "baseline_predictions.rds"),
  "Linear Regression" = file.path(out_dir, "lm_predictions.rds"),
  "Decision Tree" = file.path(out_dir, "decision_tree_predictions.rds"),
  "Random Forest" = file.path(out_dir, "random_forests_predictions.rds")
)

if (!file.exists(clean_path)) {
  stop("Missing ", clean_path, ". Please run scripts/data-cleaning.R first.")
}
missing_preds <- pred_files[!file.exists(pred_files)]
if (length(missing_preds) > 0) {
  stop("Missing model prediction file(s): ", paste(missing_preds, collapse = ", "),
       ". Run the corresponding script(s) in models/ first.")
}

if (!dir.exists("figures")) {
  dir.create("figures", recursive = TRUE)
}

# loads models
actual_weekly <- readRDS(clean_path) %>%
  filter(split == "valid") %>%
  group_by(Date) %>%
  summarise(Total_Sales = sum(Weekly_Sales, na.rm = TRUE), .groups = "drop") %>%
  mutate(Series = "Actual Sales")

model_weekly <- imap_dfr(pred_files, function(path, model_name) {
  readRDS(path) %>%
    group_by(Date) %>%
    summarise(Total_Sales = sum(pred, na.rm = TRUE), .groups = "drop") %>%
    mutate(Series = model_name)
})

plot_df <- bind_rows(actual_weekly, model_weekly) %>%
  mutate(
    Series = factor(
      Series,
      levels = c(
        "Actual Sales",
        "Baseline (Group Avg)",
        "Linear Regression",
        "Decision Tree",
        "Random Forest"
      )
    )
  )

# builds plot (AI-assisted for fine-tuning)
p_comp <- ggplot(plot_df, aes(x = Date, y = Total_Sales, color = Series, linetype = Series, linewidth = Series)) +
  geom_line(alpha = 0.9) +
  scale_x_date(date_breaks = "1 month", date_labels = "%b %Y") +
  scale_y_continuous(labels = scales::dollar) +
  scale_color_manual(values = c(
    "Actual Sales" = "#041E42",  # Walmart Deep Navy
    "Baseline (Group Avg)" = "#E5A100",  # Walmart Spark Gold (high contrast)
    "Linear Regression" = "#00A3E0",  # Walmart Sky Blue
    "Decision Tree" = "#F47321",  # Warm Orange
    "Random Forest" = "#0071CE"   # Walmart Blue
  )) +
  scale_linetype_manual(values = c(
    "Actual Sales" = "solid",
    "Baseline (Group Avg)" = "dashed",
    "Linear Regression" = "dotdash",
    "Decision Tree" = "dotted",
    "Random Forest" = "solid"
  )) +
  scale_linewidth_manual(values = c(
    "Actual Sales" = 1.2,
    "Baseline (Group Avg)" = 0.9,
    "Linear Regression" = 0.85,
    "Decision Tree" = 0.9,
    "Random Forest" = 0.95
  )) +
  labs(
    title = "Total Weekly Sales: Actuals vs. Model Predictions",
    subtitle = "52-week validation window (Nov 2011 - Oct 2012)",
    x = "Date",
    y = "Total Weekly Sales",
    color = "Series",
    linetype = "Series",
    linewidth = "Series"
  ) +
  theme_minimal() +
  theme(
    legend.position = "bottom",
    legend.key.width = unit(1.8, "cm"),
    panel.grid.minor = element_blank(),
    axis.text.x = element_text(angle = 30, hjust = 1)
  )

out_file <- file.path("figures", "model-comparison-weekly-sales.png")
ggsave(out_file, plot = p_comp, width = 10, height = 6, dpi = 300)
message(sprintf("Successfully saved plot to %s", out_file))
