# Gênero e raça/cor no ensino superior presencial do Paraná (2012–2022)

Análise da composição por gênero e por raça/cor (pretos, pardos e indígenas, PPI) de ingressantes, matriculados e
concluintes dos cursos presenciais de graduação do Paraná, com foco na localização espacial das desigualdades.
Inclui descrição, tendências (Joinpoint, Mann-Kendall), série interrompida (pandemia), modelos mistos (GLMM),
desigualdade entre municípios (Theil, razão de representação) e análise espacial (I de Moran e LISA).

Universidade Federal do Paraná (UFPR) · Grupo Gênero e Raça/Cor: Lucas Wandarti, Matheus Branco, Matheus Tavares e Mateus Madeira.

## Estrutura

| Pasta | Conteúdo |
|---|---|
| `dados/` | Bases de entrada: planilha do INEP, dicionário de dados, municípios do IBGE e Censo 2022 (SIDRA) |
| `sql/` | Importação, ajustes e análises no PostgreSQL |
| `R/` | Análises estatísticas, mapas e figuras |
| `apresentacao/` | Scripts Node que montam as apresentações (.pptx) |
| `relatorio/` | Relatório em LaTeX (abnTeX2), com tabelas e figuras já geradas |
| `saidas/` | Resultados gerados (CSV, figuras, base espacial `.gpkg`/`.shp`) |
| `entregas/` | Versões finais: relatório (PDF) e apresentações (PPTX e PDF) |
| `docs/` | `METODOLOGIA.md`: ajustes à base e validação da chave territorial |

## Requisitos

- PostgreSQL 14 ou superior (usado: 18) e um cliente SQL (DBeaver ou `psql`)
- DuckDB CLI 1.1 ou superior (só para importar o `.xlsx`)
- R 4.5 → `Rscript R/00_instalar_pacotes.R`
- Node.js 18 ou superior (apresentações) e LaTeX com `abntex2` (relatório)
- Internet na primeira execução (o pacote `geobr` baixa a malha municipal do IBGE)

O banco é acessado em `localhost:5432`, banco `inep`, usuário `postgres`. A senha vem da variável `PGPASSWORD`
(ou do arquivo `pgpass.conf`; no RStudio, ela é pedida).

## Como reproduzir

Todos os comandos rodam a partir da raiz do repositório. Os scripts SQL recriam seus objetos e podem ser reexecutados.

| Passo | Arquivo | O que faz |
|---|---|---|
| 1 | `CREATE DATABASE inep;` | Cria o banco |
| 2 | `duckdb trabalho.duckdb -f sql/00_importacao_duckdb.sql` | Importa a planilha (26.968 linhas curso × ano) |
| 3 | `sql/00b_ajustes_dicionario.sql`, `sql/00c_comentarios_dicionario.sql` | Alinha a base ao dicionário do INEP |
| 4 | `sql/01_item1_frequencias.sql` | Frequências por gênero e raça/cor |
| 5 | `sql/02a_ref_municipios_ibge.sql`, `sql/02b_item2_base_municipal.sql` | Referência do IBGE e bases municipais |
| 6 | `R/item2_base_espacial.R` | Junção com a malha e base espacial validada (399 municípios) |
| 7 | `sql/03_relatorio_analises.sql` | Análises descritivas |
| 8 | `R/relatorio_figuras_espacial.R` | Gráficos e mapas descritivos |
| 9 | `sql/04a_censo2022_populacao.sql`, `sql/04b_etapa2_paineis.sql`, `sql/04c_censo2022_sexo.sql` | Censo 2022 e painéis curso × ano e município × ano |
| 10 | `R/etapa2_01_descritiva_tendencia.R` | Taxas, Joinpoint, Mann-Kendall e série interrompida |
| 11 | `R/etapa2_02_glmm.R` | Modelos mistos (demora de 1 a 2 horas; ver abaixo) |
| 12 | `R/etapa2_03_desigualdade_espacial.R` | Theil, razão de representação, Moran e LISA |
| 13 | `R/etapa2_05_diagnostico_residuos.R`, `R/etapa2_04_numeros_apresentacao.R` | Diagnóstico dos resíduos e números dos slides |
| 14 | `R/final_01_mapa_apresentacao.R`, `R/resumo_01_figuras_apresentacao.R` | Figuras das apresentações |
| 15 | `cd apresentacao && npm install && npm run final && npm run resumo` | Gera os `.pptx` |
| 16 | `R/final_02_tabelas_latex.R`, `R/final_03_copia_figuras_relatorio.R` | Tabelas e figuras do relatório |
| 17 | `cd relatorio && pdflatex main && bibtex main && pdflatex main && pdflatex main` | Gera o PDF do relatório |

Scripts R: `Rscript R/<arquivo>.R` ou `source("R/<arquivo>.R")` no RStudio, com a raiz do repositório como diretório de trabalho.

**GLMM em paralelo (passo 11):** um processo por desfecho, depois a junção:
`DESFECHOS=ppi_mat Rscript R/etapa2_02_glmm.R` (ids: `fem_ing fem_mat fem_conc ppi_ing ppi_mat ppi_conc`) e, no fim,
`MERGE=1 Rscript R/etapa2_02_glmm.R`. O passo 13 aceita as mesmas variáveis.

**Sem o banco:** como `saidas/` e `relatorio/` já trazem os resultados, os passos 14, 15 e 17 rodam sem PostgreSQL.

`R/etapa2_00_gera_sql_censo_sexo.R` é opcional: ele gera `sql/04c_censo2022_sexo.sql`, que já está no repositório.

## Decisões metodológicas

- **PPI** = (pretos + pardos + indígenas) ÷ (total − sem declaração de cor). Só entra no denominador quem declarou cor, porque a não declaração caiu de 62% (2012) para 11,5% (2019). A proporção de não declarados entra nos modelos como análise de sensibilidade.
- **Feminino** = mulheres ÷ total. É modelado com binomial; o PPI, com binomial negativa (escolha pelo AIC).
- A unidade é o **curso em cada ano** (dados agregados): as conclusões valem para cursos e municípios, não para indivíduos.
- **Análise espacial:** taxas suavizadas por Bayes empírico, 5 vizinhos mais próximos, 999 permutações e municípios com pelo menos 30 estudantes.
- **Razão de representação:** % do grupo entre estudantes ÷ % na população (Censo 2022), por município de oferta do curso.

Detalhes dos ajustes à base e da validação da chave territorial: [`docs/METODOLOGIA.md`](docs/METODOLOGIA.md).

## Fontes dos dados

- INEP, [Censo da Educação Superior](https://www.gov.br/inep/pt-br/acesso-a-informacao/dados-abertos/microdados/censo-da-educacao-superior), 2012–2022: cursos do Paraná (`dados/INEP_Censo_PR_2012_2022.xlsx`) e dicionário de dados.
- IBGE, [API de Localidades](https://servicodados.ibge.gov.br/api/v1/localidades/estados/41/municipios) (`dados/ibge_municipios_pr.csv`).
- IBGE, Censo Demográfico 2022, SIDRA: [tabela 9605](https://sidra.ibge.gov.br/tabela/9605) (cor ou raça) e [tabela 9514](https://sidra.ibge.gov.br/tabela/9514) (sexo).
- IBGE, malha municipal 2022, via pacote [`geobr`](https://github.com/ipeaGIT/geobr).
