# =====================================================================
# Apresentação final - mapa do Paraná (ingressantes por município, 2022) em estilo simplificado,
# como no relatório parcial 1: geometria generalizada, fundo transparente, sem legenda no PNG
# (a legenda é desenhada no slide). Lê saidas/base_espacial_pr.gpkg (gerado por R/item2_base_espacial.R).
# Saída: saidas/figuras/mapa_ing_2022_apresentacao.png
# =====================================================================
suppressPackageStartupMessages({ library(sf); library(dplyr); library(ggplot2); library(rmapshaper) })
pasta <- if (dir.exists("saidas")) getwd() else "C:/Users/mathe/Downloads/BASE_TRABALHO"
mapa <- st_read(file.path(pasta, "saidas", "base_espacial_pr.gpkg"), quiet = TRUE) |>
  st_transform(5880) |>                                   # SIRGAS 2000 / Brazil Polyconic (metros)
  mutate(classe = cut(ing_total_2022, c(-Inf, 0, 100, 500, 2000, 10000, Inf),
                      labels = c("0 (sem oferta)", "1 a 100", "101 a 500", "501 a 2.000", "2.001 a 10.000", "Mais de 10.000")))
stopifnot(nrow(mapa) == 399, !anyNA(mapa$classe))
simp <- ms_simplify(mapa, keep = 0.04, keep_shapes = TRUE)   # simplificação topológica (mantém limites compartilhados)
meso <- ms_dissolve(simp, field = "no_mesorregiao")   # dissolução topológica das mesorregiões
# remove buracos (frestas da malha municipal), que apareceriam como traços soltos dentro das mesorregiões
sem_buracos <- function(g) st_sfc(lapply(g, function(p) if (inherits(p, "POLYGON")) st_polygon(p[1]) else st_multipolygon(lapply(p, function(q) q[1]))), crs = st_crs(g))
st_geometry(meso) <- sem_buracos(st_geometry(meso))
# fechamento morfológico (buffer + e -) elimina fios e lascas deixados pela malha
meso <- meso |> st_buffer(1500) |> st_buffer(-1500) |> st_make_valid()
st_geometry(meso) <- sem_buracos(st_geometry(meso))
pal <- c("0 (sem oferta)" = "#EDEDE8", "1 a 100" = "#D3E0EE", "101 a 500" = "#9DB9D5",
         "501 a 2.000" = "#5B8DBE", "2.001 a 10.000" = "#2F6DA8", "Mais de 10.000" = "#14365C")
g <- ggplot() +
  geom_sf(data = simp, aes(fill = classe), colour = "white", linewidth = 0.25) +
  geom_sf(data = meso, fill = NA, colour = "#2A3748", linewidth = 0.55) +
  scale_fill_manual(values = pal, guide = "none") + theme_void()
ggsave(file.path(pasta, "saidas", "figuras", "mapa_ing_2022_apresentacao.png"), g, width = 9, height = 6.3, dpi = 200, bg = "transparent")
cat("Gerado saidas/figuras/mapa_ing_2022_apresentacao.png\n")
