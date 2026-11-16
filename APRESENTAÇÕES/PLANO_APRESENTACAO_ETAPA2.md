# Plano da apresentação · Etapa 2 (métodos estatísticos explicáveis)

Foco: **gênero e raça/cor** (desfechos FEM = mulheres ÷ total; PPI = pretos+pardos+indígenas ÷ declarados).
Molde: o do relatório parcial 1 (16:9, kicker em caixa-alta + título-conclusão + rodapé de fonte com nº do slide;
fontes Source Serif 4 e IBM Plex Sans; azul-marinho `13294B`, azul `1F5A96`, marrom `9A4E12`, azul-claro `5B8DBE`;
figuras do R como imagem, tabelas como tabela nativa).

Legenda: **[R]** reaproveitado da apresentação 1 · **[N]** novo, resultado já disponível · **[P]** pendente dos GLMM.

## Roteiro (19 slides + anexo)

| # | Slide | Origem | Conteúdo-chave |
|---|---|---|---|
| 1 | Capa | R | "Relatório parcial 2 · Métodos estatísticos". Mesmos autores e fonte. |
| 2 | O que a etapa 1 mostrou | R (síntese do slide 19) | −23% ingressantes; mulheres 52,8→55,4%; PPI 15,6→23,9%; segregação por área; oferta concentrada. Fecha com a pergunta da etapa 2. |
| 3 | Pergunta, desfechos e delineamento | N | A evolução de FEM e PPI foi diferente entre áreas e mesorregiões? Estudo ecológico, curso × ano. Denominadores explícitos. Percurso: painel → séries → modelos → desigualdade/espaço (refaz o slide 2). |
| 4 | Base e consistência do painel | R + N | R: 26.968 registros, 250 IES, 399 municípios (slides 3–4). N: 15 checagens do painel (0 erros); 10 de 11 áreas analisadas (programas básicos só em 2022); linhas com total 0: 842 (mat), 3.534 (ing), 5.665 (conc) saem dos modelos. |
| 5 | "Sem declaração" e por que o denominador é o declarado | R (slide 5) | 62,4% (2012), 11,5% (2019), 21,6% (2022). Decisão metodológica: PPI usa declarados; sensibilidade no GLMM. |
| 6 | Taxas por 1.000 no Paraná | N | `fig_01_fem_parana`, `fig_01_ppi_parana`. PPI ingressantes 156→238,5 por 1.000 declarados (+52,9%). Feminino 528→554. Razão concluintes(t) ÷ ingressantes(t−4): 0,472 (2016) → 0,415 (2022), indicador agregado. |
| 7 | Por área, rede e mesorregião | R + N | R: números dos slides 12–14. N: `fig_01_*_area`, `_rede`, `_mesorregião` (linhas por 1.000). |
| 8 | Tendência no Paraná: Joinpoint | N | PPI ingressantes: APC +11,3%/ano até 2015, depois +1,6%; AAPC 4,6%. Feminino: APC período 0,41% (IC 0,04–0,78), inflexão 2016. Mann-Kendall: PPI τ=0,96 (p<0,001); feminino sem tendência monotônica (p=0,28). |
| 9 | Tendência por área, rede e mesorregião | N | `fig_02_aapc_matriculados`. PPI matriculados: de +2,4% (Noroeste) a +11,8% (Norte Pioneiro); rede pública +6,1% vs privada +4,3%. Feminino: Agricultura/veterinária +2,4%, Ciências naturais −1,0%; pública −0,5% vs privada +0,8%. |
| 10 | Pandemia (2020): série interrompida | N | `fig_03_its_agregada`. Sem mudança de nível significativa; feminino matriculados: inclinação +1%/ano após 2020 (p=0,002). 11 pontos = baixo poder; dispersão 2–56 → IC de quasi-Poisson. |
| 11 | GLMM: modelo e diagnóstico | P | Fórmula, Poisson × NB (AIC), DHARMa (`fig_04_dharma_*`), zeros. ZINB dispensado (ganho de 257 no AIC em 148 mil). |
| 12 | GLMM: IRR e APC por área e mesorregião | P | `fig_04_apc_glmm`; LRT ano×área e ano×mesorregião. Responde a pergunta central. |
| 13 | GLMM: o crescimento de PPI é só registro? | P | ITS no painel + modelo com a proporção sem declaração. Compara IRR do ano com e sem ajuste. |
| 14 | Quanto varia entre municípios e cursos (ICC) | P | `04_glmm_icc`, `04_glmm_variancias`. |
| 15 | Desigualdade entre municípios | N | `fig_05_theil`. Theil PPI matriculados 0,076→0,030 (p=0,003); concluintes 0,110→0,037. Feminino estável (≈0,003). Parcela entre mesorregiões: PPI ing 38→55%. |
| 16 | Razão de representação | N | `fig_05_razao_representacao`. PPI: 22,0% dos matriculados declarados vs 34,6% da população (Censo 2022): RR 0,39 (2012) → 0,64 (2022); todas as mesorregiões abaixo de 1 (Sudeste 0,52; Noroeste 0,71). |
| 17 | Autocorrelação espacial | N | `fig_06_lisa`. I de Moran PPI ingressantes 0,144 (p=0,017) em 2012 → 0,083 (p=0,10) em 2022; feminino ≈ 0 (sem padrão). Poucos clusters LISA (3 Alto-Alto). |
| 18 | Limitações | R + N | R: slide 18. N: falácia ecológica; RR usa população 2022 fixa e local de oferta (mobilidade); Joinpoint com 11 pontos; Moran com 55–73 municípios; sem causalidade. |
| 19 | Síntese e próximos passos | R + N | Resultados da etapa 2 + painel interativo (etapa 3). |
| A | Anexo | R | Frequências por gênero e raça/cor (slides 6–8), medidas-resumo (15), concentração municipal (16–17). |

## Leituras já seguras (podem ir ao slide)

- **PPI cresce forte e de forma monótona** (Mann-Kendall τ 0,89–1,00); a taxa de crescimento **desacelera após 2015** nos três
  momentos (ingresso, matrícula, conclusão). Cuidado: 2012–2015 coincide com a queda da não declaração, então parte do ritmo
  inicial pode ser registro. O slide 13 (GLMM com sensibilidade) é o que fecha esse ponto.
- **Gênero é estável**: variações < 0,5%/ano, sem tendência de Mann-Kendall; as diferenças estão entre áreas (agricultura sobe,
  ciências naturais cai) e redes (privada feminiza, pública não).
- **Convergência territorial do PPI**: Theil, Gini e CV caem; a distribuição do PPI entre municípios se aproxima da dos estudantes.
- **PPI segue sub-representado** em relação à população, mesmo com a melhora.
- **Espaço**: dependência espacial fraca e instável; não sustenta narrativa de "regiões vizinhas semelhantes".

## Decisões que preciso de você

1. Anexo: manter as frequências da apresentação 1 ou só citar a etapa anterior?
2. Slides 11–14 dependem dos GLMM; vou montar o deck com tudo e marcar esses quatro até os números chegarem.
3. Idioma dos rótulos de mesorregião nos gráficos: nome completo ("Norte Pioneiro Paranaense") ou curto ("Norte Pioneiro")?
