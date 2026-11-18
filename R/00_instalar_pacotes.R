# Instala os pacotes R usados no projeto (rodar uma vez).
pacotes <- c("DBI", "RPostgres", "rstudioapi", "dplyr", "tidyr", "purrr", "readr", "jsonlite",
             "ggplot2", "scales", "png", "sf", "geobr", "spdep", "rmapshaper",
             "segmented", "trend", "glmmTMB", "DHARMa", "emmeans", "broom.mixed", "performance")
faltam <- setdiff(pacotes, rownames(installed.packages()))
if (length(faltam)) install.packages(faltam)
cat("Pacotes OK:", length(pacotes), "\n")
