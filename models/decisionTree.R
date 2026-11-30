library(tidyverse)
library(tidymodels)

set.seed(42)
source("scripts/eval-wmae.R")

# The repository's tracked clean data directory uses uppercase "Data".
clean_path <- file.path("Data", "clean", "train_merged_clean.rds")
test_path  <- file.path("Data", "clean", "test_merged_clean.rds")
out_dir    <- file.path("models", "outputs")

if (!file.exists(clean_path)) {
  stop("Missing ", clean_path, ". Run scripts/data-cleaning.R first.")
}
if (!file.exists(test_path)) {
  stop("Missing ", test_path, ". Run scripts/data-cleaning.R first.")
}
if (!dir.exists(out_dir)) {
  dir.create(out_dir, recursive = TRUE)
}

train_merged <- readRDS(clean_path)
test_raw     <- readRDS(test_path)

prep_df <- function(df) {
  df |>
    select(-any_of(c("split", "Date")))
}

train_set <- train_merged |> filter(split == "train") |> prep_df()

valid_set_raw <- train_merged |> filter(split == "valid")
valid_set <- valid_set_raw |> prep_df()

test_clean <- test_raw |> prep_df()

tree_model <- decision_tree(
  tree_depth = 20L,
  min_n = 20L,
  cost_complexity = 0.0001
) |>
  set_engine("rpart") |>
  set_mode("regression")

tree_workflow <- workflow() |>
  add_model(tree_model) |>
  add_recipe(recipe(Weekly_Sales ~ ., data = train_set))

tree_fit <- fit(tree_workflow, data = train_set)

valid_pred <- valid_set_raw |>
  mutate(pred = predict(tree_fit, new_data = valid_set)$.pred)

val_wmae <- calc_wmae(
  valid_pred$Weekly_Sales,
  valid_pred$pred,
  valid_pred$IsHoliday
)
val_mae <- mean(
  abs(valid_pred$Weekly_Sales - valid_pred$pred),
  na.rm = TRUE
)

message(sprintf("Decision Tree WMAE: $%.2f | MAE: $%.2f", val_wmae, val_mae))

saveRDS(
  valid_pred |> select(Date, Store, Dept, IsHoliday, Weekly_Sales, pred),
  file.path(out_dir, "decision_tree_predictions.rds")
)

test_preds <- predict(tree_fit, new_data = test_clean)

tree_output <- test_raw |>
  mutate(sales = test_preds$.pred) |>
  select(date = Date, store = Store, dept = Dept, sales)

saveRDS(tree_output, file.path(out_dir, "decision_tree_predictions.rds"))