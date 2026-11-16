# =====================================================================
# Etapa 2 - (7) Números para a apresentação
# Reúne em um JSON os resultados que aparecem nos slides, lidos dos CSVs de
# saidas/etapa2 (gerados pelos scripts etapa2_01 a etapa2_03). O deck
# (APRESENTAÇÕES/build_deck_etapa2.js) lê este arquivo: nenhum número é digitado à mão.
# Saída: saidas/etapa2/numeros_apresentacao.json
# =====================================================================
suppressPackageStartupMessages({ library(readr); library(dplyr); library(tidyr); library(jsonlite) })
pasta <- if (dir.exists("saidas/etapa2")) "saidas/etapa2" else "C:/Users/mathe/Downloads/BASE_TRABALHO/saidas/etapa2"
r <- \(f) suppressMessages(read_csv2(file.path(pasta, f), show_col_types = FALSE))
nomes <- c(fem_ing = "Feminino · ingressantes", fem_mat = "Feminino · matriculados", fem_conc = "Feminino · concluintes",
           ppi_ing = "PPI · ingressantes", ppi_mat = "PPI · matriculados", ppi_conc = "PPI · concluintes")
ordem <- names(nomes)

desc <- r("01_descritiva_series.csv") |> filter(nivel == "Paraná")
taxas <- desc |> filter(ano %in% c(2012, 2022)) |>
  select(ano, tx_ing_fem, tx_mat_fem, tx_conc_fem, tx_ing_ppi, tx_mat_ppi, tx_conc_ppi) |>
  pivot_longer(-ano, names_to = "ind", values_to = "tx") |> mutate(ind = sub("tx_", "", ind)) |>
  pivot_wider(names_from = ano, values_from = tx, names_prefix = "a") |>
  mutate(var_pct = 100 * (a2022 / a2012 - 1), var_abs = a2022 - a2012)
razao <- desc |> filter(ano %in% c(2016, 2022)) |> select(ano, razao_conc_ing4)

jp <- r("02_joinpoint.csv") |> filter(nivel == "Paraná") |> mutate(ord = match(desfecho, ordem)) |> arrange(ord)
mk <- r("02_mann_kendall.csv") |> filter(grupo_nome == "Paraná") |> mutate(ord = match(desfecho, ordem)) |> arrange(ord)
its_agg <- r("03_its_agregada.csv") |> filter(termo %in% c("pos", "tempo_pos")) |> mutate(ord = match(desfecho, ordem)) |> arrange(ord, termo)

mod <- r("04_glmm_modelos.csv")
aic <- r("04_glmm_aic.csv") |> mutate(ord = match(desfecho, ordem)) |> arrange(ord)
diag <- r("04_glmm_diagnostico.csv") |> filter(grepl("final", modelo)) |> mutate(ord = match(desfecho, ordem)) |> arrange(ord)
lrt <- r("04_glmm_lrt.csv") |> mutate(ord = match(desfecho, ordem)) |> arrange(ord)
icc_ppi <- r("04_glmm_icc.csv") |> filter(startsWith(desfecho, "ppi")) |> select(desfecho, ICC_adjusted, ICC_unadjusted)
icc_fem <- r("04_glmm_icc_binomial.csv")
vc <- r("04_glmm_variancias.csv")
its_p <- r("04_glmm_its.csv") |> mutate(ord = match(desfecho, ordem)) |> arrange(ord)
sens <- r("04_glmm_sensibilidade.csv") |> mutate(ord = match(desfecho, ordem)) |> arrange(ord)
apc <- r("04_glmm_apc.csv")
lim <- \(d, f) d |> filter(fator == f) |> group_by(desfecho) |>
  summarise(max_nivel = nivel[which.max(APC)], max_apc = max(APC), min_nivel = nivel[which.min(APC)], min_apc = min(APC), .groups = "drop")

jp_grupos <- r("02_joinpoint.csv") |> filter(nivel != "Paraná", etapa == "Matriculados") |>
  select(desfecho, nivel, grupo_nome, AAPC, AAPC_inf, AAPC_sup, joinpoint)

des <- r("05_desigualdade.csv") |> filter(ano %in% c(2012, 2022)) |> select(desfecho, ano, theil, pct_entre, gini, cv_pond)
des_t <- r("05_desigualdade_tendencia.csv")
rr <- r("05_razao_representacao.csv")
rr_pr <- rr |> filter(mesorregiao == "Paraná", ano %in% c(2012, 2022)) |> select(ano, pct_ppi_pop, pct_ppi_ing, pct_ppi_mat, pct_ppi_conc, rr_ing, rr_mat, rr_conc, pct_fem_pop, pct_fem_ing, pct_fem_mat, pct_fem_conc, rr_fem_ing, rr_fem_mat, rr_fem_conc)
rr_m22 <- rr |> filter(mesorregiao != "Paraná", ano == 2022) |> select(mesorregiao, rr_mat, rr_fem_mat, pct_fem_mat) |> arrange(rr_mat)
rr_m12 <- rr |> filter(mesorregiao != "Paraná", ano == 2012) |> select(mesorregiao, rr_mat)
moran <- r("06_moran.csv"); lisa <- r("06_lisa_resumo.csv")
fem_disp <- r("05_fem_dispersao_municipal.csv")

out <- list(
  nomes = as.list(nomes), taxas = taxas, razao_conc = razao, jp = jp, mk = mk, its_agregada = its_agg,
  modelos = mod, aic = aic, diag = diag, lrt = lrt, icc_ppi = icc_ppi, icc_fem = icc_fem, variancias = vc,
  its_painel = its_p, jp_grupos = jp_grupos, sens = sens, apc_area = lim(apc, "area"), apc_meso = lim(apc, "mesorregiao"),
  apc_fem_area = apc |> filter(fator == "area", startsWith(desfecho, "fem_mat")) |> select(nivel, APC, APC_inf, APC_sup),
  desig = des, desig_tend = des_t, rr_pr = rr_pr, rr_meso_2022 = rr_m22, rr_meso_2012 = rr_m12, moran = moran, lisa = lisa, fem_disp = fem_disp)
write_json(out, file.path(pasta, "numeros_apresentacao.json"), auto_unbox = TRUE, digits = NA, na = "null", pretty = TRUE)
cat("Gravado:", file.path(pasta, "numeros_apresentacao.json"), "\n")
