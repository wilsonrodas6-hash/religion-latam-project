# 02_analysis.R
# Religious affiliation in Latin America, 2009 to 2017 (Latinobarómetro)
# Run from the top in a fresh R session (Session > Restart R).

library(dplyr)
library(tidyr)
library(ggplot2)

dir.create("04_analyze/outputs", recursive = TRUE, showWarnings = FALSE)
cap <- theme(plot.caption = element_text(hjust = 0), plot.caption.position = "plot")

# ---- 1. Setup: build the analysis file ----------------------------------
lb <- readRDS("processed_data/latinobarometro_harmonized.rds") %>%
  filter(country != "Spain") %>%                      # outside the 18-country scope
  mutate(religion_group = case_when(
    is.na(religion) ~ "Missing",
    religion == "Catholic" ~ "Catholic",
    religion %in% c("Evangelical, unspecified", "Evangelical Baptist",
                    "Evangelical Methodist", "Evangelical Pentecostal",
                    "Protestant") ~ "Evangelical/Protestant",
    religion %in% c("No religion", "Agnostic", "Atheist",
                    "Believer, not belonging to a church") ~ "No religion",
    religion %in% c("Don't know", "No answer / refused") ~ "Missing",
    TRUE ~ "Other religion"))
saveRDS(lb, "processed_data/lb_analysis.rds")

stopifnot(nrow(lb) == 121266, length(unique(lb$country)) == 18)

focus <- c("Dominican Rep.", "Nicaragua", "El Salvador", "Mexico", "Honduras")
lb_ok <- lb %>% filter(religion_group != "Missing")
lb5   <- lb %>% filter(!country %in% focus)

# ---- 2. Trend by year ---------------------------------------------------
shares <- lb_ok %>%
  group_by(year, religion_group) %>%
  summarise(w = sum(weight), n = n(), .groups = "drop") %>%
  group_by(year) %>%
  mutate(weighted = 100 * w / sum(w), unweighted = 100 * n / sum(n)) %>%
  ungroup()
max(abs(shares$weighted - shares$unweighted))          # about 0.35

shares %>% select(year, religion_group, weighted) %>%
  mutate(weighted = round(weighted, 1)) %>%
  pivot_wider(names_from = religion_group, values_from = weighted) %>%
  write.csv("04_analyze/outputs/trend_religion.csv", row.names = FALSE)

ggplot(shares, aes(year, weighted, colour = religion_group)) +
  geom_line() + geom_point() +
  scale_x_continuous(breaks = c(2009, 2011, 2013, 2015, 2016, 2017),
                     guide = guide_axis(n.dodge = 2)) +
  labs(x = NULL, y = "Share of respondents (%)", colour = NULL,
       title = "Religious affiliation in Latin America, 2009 to 2017",
       caption = "Source: Latinobarómetro. 18 countries. Weighted. Missing responses excluded.") + cap
ggsave("04_analyze/outputs/trend_religion.png", width = 8, height = 5, dpi = 150)

# ---- 3. Ecuador vs region ----------------------------------------------
compare_ecu <- function(y1, y2, who = "Ecuador") {
  g <- function(d, yr) {
    t <- d %>% filter(year == yr) %>% group_by(religion_group) %>%
      summarise(w = sum(weight), w2 = sum(weight^2), .groups = "drop")
    n_eff <- sum(t$w)^2 / sum(t$w2)
    t %>% mutate(share = 100 * w / sum(w),
                 se = 100 * sqrt((share/100) * (1 - share/100) / n_eff)) %>%
      select(religion_group, share, se)
  }
  ec_a <- g(filter(lb_ok, country == who), y1); ec_b <- g(filter(lb_ok, country == who), y2)
  rg_a <- g(lb_ok, y1);                         rg_b <- g(lb_ok, y2)
  ec_a %>% rename(e1 = share, se_e1 = se) %>%
    left_join(ec_b %>% rename(e2 = share, se_e2 = se), by = "religion_group") %>%
    left_join(rg_a %>% select(religion_group, r1 = share), by = "religion_group") %>%
    left_join(rg_b %>% select(religion_group, r2 = share), by = "religion_group") %>%
    mutate(ecu_change = e2 - e1, ecu_moe = 1.96 * sqrt(se_e1^2 + se_e2^2),
           reg_change = r2 - r1, level_gap = e2 - r2, change_gap = ecu_change - reg_change) %>%
    select(religion_group, ecu_start = e1, ecu_end = e2, ecu_change, ecu_moe,
           reg_start = r1, reg_end = r2, reg_change, level_gap, change_gap) %>%
    mutate(across(where(is.numeric), ~ round(.x, 1)))
}
ecu_tbl <- compare_ecu(2009, 2017)
print(ecu_tbl, width = Inf)                            # includes Other religion
write.csv(ecu_tbl, "04_analyze/outputs/ecuador_vs_region.csv", row.names = FALSE)

# ---- 4. Countries: change 2009 to 2017 with margins ---------------------
moe_tbl <- lb_ok %>%
  filter(year %in% c(2009, 2017)) %>%
  group_by(country, year) %>%
  mutate(tot = sum(weight), n_eff = sum(weight)^2 / sum(weight^2)) %>%
  group_by(country, year, religion_group) %>%
  summarise(share = 100 * sum(weight) / first(tot), n_eff = first(n_eff), .groups = "drop") %>%
  mutate(se = 100 * sqrt((share/100) * (1 - share/100) / n_eff)) %>%
  select(country, year, religion_group, share, se) %>%
  pivot_wider(names_from = year, values_from = c(share, se)) %>%
  mutate(change = share_2017 - share_2009,
         moe = 1.96 * sqrt(se_2009^2 + se_2017^2),
         verdict = case_when(abs(change) > moe + 0.25 ~ "Clear change",
                             abs(change) < moe - 0.25 ~ "Within noise",
                             TRUE ~ "Borderline")) %>%
  mutate(across(c(share_2009, share_2017, change, moe), ~ round(.x, 1)))
moe_tbl %>% select(country, religion_group, share_2009, share_2017, change, moe, verdict) %>%
  arrange(religion_group, change) %>%
  write.csv("04_analyze/outputs/country_change.csv", row.names = FALSE)

# ---- 5. Age -------------------------------------------------------------
age_tbl <- function(d, g) {
  d %>% filter(religion_group != "Missing", !is.na(age_group)) %>%
    group_by(year, age_group, religion_group) %>%
    summarise(w = sum(weight), .groups = "drop") %>%
    group_by(year, age_group) %>% mutate(share = 100 * w / sum(w)) %>% ungroup() %>%
    filter(religion_group == g) %>% select(age_group, year, share) %>%
    pivot_wider(names_from = year, values_from = share) %>%
    mutate(change_09_17 = `2017` - `2009`, across(where(is.numeric), ~ round(.x, 1)))
}
age_out <- bind_rows(
  lapply(c("Catholic", "No religion", "Evangelical/Protestant"),
         function(g) mutate(age_tbl(lb, g), group = g, countries = "All 18")),
  lapply(c("Catholic", "No religion"),
         function(g) mutate(age_tbl(lb5, g), group = g, countries = "Without the five")))
write.csv(age_out, "04_analyze/outputs/age_tables.csv", row.names = FALSE)

lb %>% filter(religion_group %in% c("Catholic", "No religion"), !is.na(age_group)) %>%
  filter(religion_group != "Missing") %>%
  group_by(year, age_group, religion_group) %>% summarise(w = sum(weight), .groups = "drop") %>%
  group_by(year, age_group) %>% mutate(share = 100 * w / sum(w)) %>% ungroup() %>%
  ggplot(aes(year, share, colour = age_group)) +
  geom_line() + geom_point() + facet_wrap(~ religion_group, scales = "free_y") +
  scale_x_continuous(breaks = c(2009, 2011, 2013, 2015, 2016, 2017),
                     guide = guide_axis(n.dodge = 2)) +
  labs(x = NULL, y = "Share of respondents (%)", colour = "Age group",
       title = "Religious affiliation by age group, 2009 to 2017",
       caption = "Source: Latinobarómetro. 18 countries. Weighted. Missing responses excluded.") + cap
ggsave("04_analyze/outputs/religion_by_age.png", width = 9, height = 5, dpi = 150)

# ---- 6. Education -------------------------------------------------------
edu_levels <- c("Illiterate", "Primary incomplete", "Primary complete",
                "Secondary / vocational incomplete", "Secondary / vocational complete",
                "Higher education incomplete", "Higher education complete")
lb_edu <- lb_ok %>%
  filter(education_level %in% edu_levels) %>%
  mutate(education_level = factor(education_level, levels = edu_levels))
band2 <- grep("^26", unique(as.character(lb$age_group)), value = TRUE)   # label has a long dash

edu_tbl <- function(d, g) {
  d %>% group_by(year, education_level) %>%
    summarise(share = 100 * sum(weight[religion_group == g]) / sum(weight), .groups = "drop") %>%
    pivot_wider(names_from = year, values_from = share) %>%
    mutate(change_09_17 = `2017` - `2009`, across(where(is.numeric), ~ round(.x, 1)))
}
edu_out <- bind_rows(lapply(c("No religion", "Catholic"), function(g) bind_rows(
  mutate(edu_tbl(lb_edu, g), group = g, version = "All ages"),
  mutate(edu_tbl(filter(lb_edu, age_group == band2), g), group = g, version = "Age 26-40"),
  mutate(edu_tbl(filter(lb_edu, !country %in% focus), g), group = g, version = "Without the five"))))
write.csv(edu_out, "04_analyze/outputs/education_tables.csv", row.names = FALSE)

# ---- 7. The 2015 to 2016 jump ------------------------------------------
trend_sub <- function(d) {
  d %>% filter(religion_group != "Missing") %>%
    group_by(year, religion_group) %>% summarise(w = sum(weight), .groups = "drop") %>%
    group_by(year) %>% mutate(share = 100 * w / sum(w)) %>% ungroup() %>%
    select(year, religion_group, share) %>%
    pivot_wider(names_from = religion_group, values_from = share) %>%
    mutate(across(-year, ~ round(.x, 1)))
}
all18 <- trend_sub(lb); no5 <- trend_sub(lb5); only5 <- trend_sub(filter(lb, country %in% focus))
steps <- data.frame(
  period = paste(head(all18$year, -1), tail(all18$year, -1), sep = " to "),
  all18 = round(diff(all18$`No religion`), 1),
  no5   = round(diff(no5$`No religion`), 1),
  only5 = round(diff(only5$`No religion`), 1))
print(steps)
write.csv(steps, "04_analyze/outputs/none_steps.csv", row.names = FALSE)

five_trace <- lb_ok %>% filter(country %in% focus) %>%
  group_by(country, year) %>%
  summarise(none = 100 * sum(weight[religion_group == "No religion"]) / sum(weight), .groups = "drop") %>%
  pivot_wider(names_from = year, values_from = none) %>%
  mutate(across(-country, ~ round(.x, 1)))
write.csv(five_trace, "04_analyze/outputs/five_countries_trace.csv", row.names = FALSE)

bind_rows(mutate(all18, set = "All 18 countries"), mutate(no5, set = "13 countries without the five")) %>%
  ggplot(aes(year, `No religion`, colour = set)) +
  geom_line() + geom_point() +
  scale_x_continuous(breaks = c(2009, 2011, 2013, 2015, 2016, 2017),
                     guide = guide_axis(n.dodge = 2)) +
  labs(x = NULL, y = "Share reporting no religion (%)", colour = NULL,
       title = "No religion, with and without five countries",
       caption = "Source: Latinobarómetro. Weighted. Missing responses excluded.") + cap
ggsave("04_analyze/outputs/none_with_without_five.png", width = 8, height = 5, dpi = 150)