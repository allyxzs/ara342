#!/usr/bin/env escript
%% -*- coding: utf-8 -*-
%% gerar_svg.escript — regenera assets/grafico.svg a partir do código.
%%
%% O gráfico é montado à mão em src/ara342_svg.erl (determinístico
%% byte a byte). Rode com `escript tools/gerar_svg.escript`; o CI
%% regenera e confere com `git diff --exit-code assets/grafico.svg`.

main(_) ->
    io:setopts([{encoding, unicode}]),
    Raiz = filename:dirname(filename:dirname(escript:script_name())),
    [carregar(Raiz, Modulo)
     || Modulo <- ["ara342_util", "ara342_markov", "ara342_svg"]],
    Destino = filename:join([Raiz, "assets", "grafico.svg"]),
    ok = file:write_file(
           Destino,
           unicode:characters_to_binary(ara342_svg:gerar_grafico_svg())),
    io:format("assets/grafico.svg regenerado.~n"),
    erlang:halt(0, [{flush, true}]).

carregar(Raiz, Modulo) ->
    Caminho = filename:join([Raiz, "src", Modulo ++ ".erl"]),
    {ok, Nome, Binario} = compile:file(Caminho, [binary, report_errors]),
    {module, Nome} = code:load_binary(Nome, Caminho, Binario),
    ok.
