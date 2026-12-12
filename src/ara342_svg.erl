%% -*- coding: utf-8 -*-
%% ara342_svg.erl — o gráfico de assets/grafico.svg, gerado à mão.
%%
%% O SVG é montado como texto, com coordenadas calculadas das
%% distribuições estacionárias reais (clima e urna de Ehrenfest):
%% a saída é determinística byte a byte. Um teste compara o arquivo
%% versionado com esta função, e o CI regenera o arquivo e confere
%% com git diff. O texto termina com quebra de linha (o editor web
%% do GitHub sempre acrescenta uma ao salvar).

-module(ara342_svg).

-export([gerar_grafico_svg/0]).

gerar_grafico_svg() ->
    {NomesClima, PClima} = ara342_markov:clima(),
    PiClima = ara342_markov:estacionaria(PClima),
    {NomesEhrenfest, PEhrenfest} = ara342_markov:ehrenfest(4),
    PiEhrenfest = ara342_markov:estacionaria(PEhrenfest),
    Linhas =
        ["<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"760\" "
         "height=\"400\" viewBox=\"0 0 760 400\">",
         "  <rect width=\"760\" height=\"400\" fill=\"#0d1117\"/>",
         "  <text x=\"380\" y=\"42\" fill=\"#e6edf3\" "
         "font-family=\"monospace\" font-size=\"21\" "
         "text-anchor=\"middle\">Distribuições estacionárias</text>",
         "  <text x=\"190\" y=\"78\" fill=\"#8b949e\" "
         "font-family=\"monospace\" font-size=\"15\" "
         "text-anchor=\"middle\">clima: sol, nublado, chuva</text>",
         "  <text x=\"570\" y=\"78\" fill=\"#8b949e\" "
         "font-family=\"monospace\" font-size=\"15\" "
         "text-anchor=\"middle\">Ehrenfest (4 bolas): binomial</text>"]
        ++ barras(NomesClima, PiClima, 70, "#58a6ff")
        ++ barras(NomesEhrenfest, PiEhrenfest, 430, "#3fb950")
        ++ ["  <line x1=\"50\" y1=\"330\" x2=\"710\" y2=\"330\" "
            "stroke=\"#8b949e\" stroke-width=\"1\"/>",
            "  <text x=\"380\" y=\"382\" fill=\"#8b949e\" "
            "font-family=\"monospace\" font-size=\"13\" "
            "text-anchor=\"middle\">ARA 342 — Processos Estocásticos "
            "em Erlang</text>",
            "</svg>"],
    lists:flatten([[Linha, "\n"] || Linha <- Linhas]).

%% Barras a partir de X0, base em y=330, altura máxima 220 para π=0,5.
barras(Nomes, Pi, X0, Cor) ->
    Largura = 56,
    Espaco = 24,
    Pares = lists:zip(lists:seq(0, length(Pi) - 1),
                      lists:zip(Nomes, Pi)),
    lists:flatmap(
      fun({I, {Nome, Valor}}) ->
              X = X0 + I * (Largura + Espaco),
              Altura = Valor * 440.0,
              Y = 330.0 - Altura,
              Centro = X + Largura div 2,
              [lists:flatten(
                 io_lib:format(
                   "  <rect x=\"~p\" y=\"~s\" width=\"~p\" "
                   "height=\"~s\" fill=\"~s\"/>",
                   [X, um_decimal(Y), Largura, um_decimal(Altura), Cor])),
               lists:flatten(
                 io_lib:format(
                   "  <text x=\"~p\" y=\"~s\" fill=\"#e6edf3\" "
                   "font-family=\"monospace\" font-size=\"14\" "
                   "text-anchor=\"middle\">~s</text>",
                   [Centro, um_decimal(Y - 8.0),
                    ara342_util:formatar(Valor, 4)])),
               lists:flatten(
                 io_lib:format(
                   "  <text x=\"~p\" y=\"352\" fill=\"#e6edf3\" "
                   "font-family=\"monospace\" font-size=\"14\" "
                   "text-anchor=\"middle\">~s</text>",
                   [Centro, Nome]))]
      end, Pares).

um_decimal(Valor) ->
    ara342_util:formatar(Valor, 1).
