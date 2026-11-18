# =====================================================================
# Figuras da apresentação resumida (desigualdades espaciais).
# Entradas: saídas já geradas por R/etapa2_01..05, R/relatorio_figuras_espacial.R
#           e R/final_01_mapa_apresentacao.R (não precisa do banco).
# Saídas em saidas/resumo/:
#   - cópias das figuras sem a linha de rodapé (a fonte vai no slide);
#   - fig_lisa_ppi.png: clusters LISA do % PPI (ingressantes e matriculados), 2012 e 2022;
#   - lisa_clusters_nomeados.csv: municípios em cluster significativo, com nome.
# =====================================================================
suppressPackageStartupMessages({ library(sf); library(dplyr); library(ggplot2); library(png) })

raiz <- if (file.exists("saidas")) "." else ".."
saida <- file.path(raiz, "saidas", "resumo")
dir.create(saida, showWarnings = FALSE, recursive = TRUE)

# ---------------------------------------------------------------------
# 1. Remove a última linha de texto (rodapé "Fonte: ... Elaboração própria.")
#    Detecta as linhas com tinta; o último bloco contínuo é o rodapé.
# ---------------------------------------------------------------------
sem_rodape <- function(origem, destino, folga = 6) {
  img <- readPNG(origem)
  tinta <- if (dim(img)[3] == 4) img[, , 4] > 0.1 else apply(img[, , 1:3], c(1, 2), min) < 0.85
  linha <- rowSums(tinta) > 0
  ult <- max(which(linha))
  ini <- ult
  while (ini > 1 && linha[ini - 1]) ini <- ini - 1
  corte <- max(1, ini - folga)
  writePNG(img[seq_len(corte), , , drop = FALSE], destino)
  cat(basename(origem), ": removidas", dim(img)[1] - corte, "linhas de pixels\n")
}
sem_rodape(file.path(raiz, "saidas", "figuras", "02_serie_indicadores.png"), file.path(saida, "02_serie_indicadores.png"))
sem_rodape(file.path(raiz, "saidas", "etapa2", "fig_05_razao_representacao.png"), file.path(saida, "fig_05_razao_representacao.png"))
sem_rodape(file.path(raiz, "saidas", "etapa2", "fig_05_theil.png"), file.path(saida, "fig_05_theil.png"))

# ---------------------------------------------------------------------
# 2. Mapa LISA do % PPI (sem rodapé), a partir de saidas/etapa2/06_lisa_municipios.csv
#    (mesmos clusters de R/etapa2_03_desigualdade_espacial.R: Bayes empírico,
#    5 vizinhos mais próximos, 999 permutações, municípios com >= 30 no denominador)
# ---------------------------------------------------------------------
malha <- st_read(file.path(raiz, "saidas", "base_espacial_pr.gpkg"), quiet = TRUE) |>
  select(cod_municipio = co_municipio, municipio = no_municipio, mesorregiao = no_mesorregiao)
# a malha tem frestas mínimas entre municípios: um buffer pequeno antes da união
# evita que as divisas internas apareçam como pontilhado no contorno das mesorregiões
sf_use_s2(FALSE)
meso <- suppressWarnings(suppressMessages(
  malha |> st_make_valid() |> st_buffer(0.003) |> group_by(mesorregiao) |> summarise(.groups = "drop")))

lisa <- read.csv2(file.path(raiz, "saidas", "etapa2", "06_lisa_municipios.csv"), encoding = "UTF-8") |>
  mutate(cod_municipio = as.integer(cod_municipio))
niveis <- c("Alto-Alto", "Baixo-Baixo", "Alto-Baixo", "Baixo-Alto", "Não significativo")
pal <- c("Alto-Alto" = "#14365C", "Baixo-Baixo" = "#9DB9D5", "Alto-Baixo" = "#B5562B",
         "Baixo-Alto" = "#F2B77C", "Não significativo" = "#E3E3DC")

ppi <- lisa |> filter(grepl("PPI", indicador)) |>
  mutate(cluster = factor(cluster, niveis),
         painel = sub("% PPI · ", "PPI · ", indicador))
mapas <- malha |> inner_join(ppi, by = "cod_municipio")

g <- ggplot() +
  geom_sf(data = malha, fill = "#FAFAF7", colour = "#E6E6E0", linewidth = .05) +
  geom_sf(data = mapas, aes(fill = cluster), colour = "white", linewidth = .05) +
  geom_sf(data = meso, fill = NA, colour = "grey30", linewidth = .3) +
  scale_fill_manual(values = pal, drop = FALSE) +
  facet_grid(painel ~ ano, switch = "y") +
  theme_void(base_size = 13) +
  theme(plot.background = element_rect(fill = "white", colour = NA),
        strip.text = element_text(face = "bold", margin = margin(4, 4, 4, 4)),
        strip.text.y.left = element_text(angle = 90),
        legend.position = "bottom", legend.text = element_text(size = 11)) +
  labs(fill = NULL)
ggsave(file.path(saida, "fig_lisa_ppi.png"), g, width = 8, height = 6.4, dpi = 170, bg = "white")

# ---------------------------------------------------------------------
# 3. Municípios em cluster significativo (para o texto do slide)
# ---------------------------------------------------------------------
nomeados <- lisa |> filter(cluster != "Não significativo") |>
  left_join(st_drop_geometry(malha), by = "cod_municipio") |>
  select(indicador, ano, cluster, municipio, mesorregiao, tx_eb) |>
  arrange(indicador, ano, cluster)
write.csv2(nomeados, file.path(saida, "lisa_clusters_nomeados.csv"), row.names = FALSE, fileEncoding = "UTF-8")
print(nomeados)
cat("\nConcluído. Arquivos em", saida, "\n")
