%% -*- coding: utf-8 -*-
%% ara342_web.erl — servidor HTTP próprio, só em 127.0.0.1.
%%
%% Servidor mínimo sobre gen_tcp (kernel do OTP; zero dependências).
%% Escuta SOMENTE em 127.0.0.1, porta padrão 3420, e responde:
%%
%%   GET /                                   página HTML em pt-BR
%%   GET /api/estacionaria?exemplo=clima     distribuição estacionária
%%   GET /api/ruina?capital=5&meta=10&p=0.5  ruína do jogador
%%   GET /api/fila?lambda=2&mu=3             fila M/M/1
%%   GET /api/poisson?taxa=2&tempo=10        processo de Poisson
%%   GET /api/grafico.svg                    gráfico das estacionárias
%%
%% Contrato: parâmetro ausente ou inválido -> 400; rota desconhecida
%% -> 404; método diferente de GET -> 405. JSON montado à mão
%% (ara342_json), charset=utf-8 em todas as respostas.

-module(ara342_web).

-export([servir/1]).

servir(Porta) ->
    {ok, Escuta} = gen_tcp:listen(
                     Porta,
                     [binary, {packet, raw}, {active, false},
                      {reuseaddr, true}, {ip, {127, 0, 0, 1}}]),
    io:format("ARA 342 servindo em http://127.0.0.1:~p/ "
              "(Ctrl+C para parar)~n", [Porta]),
    aceitar(Escuta).

aceitar(Escuta) ->
    case gen_tcp:accept(Escuta) of
        {ok, Cliente} ->
            atender(Cliente),
            aceitar(Escuta);
        {error, _Motivo} ->
            aceitar(Escuta)
    end.

atender(Cliente) ->
    case ler_requisicao(Cliente, <<>>) of
        {ok, Dados} ->
            [Linha | _] = string:split(binary_to_list(Dados), "\r\n"),
            case string:split(Linha, " ", all) of
                [Metodo, Alvo | _] ->
                    {Codigo, Tipo, Corpo} = rotear(Metodo, Alvo),
                    responder(Cliente, Codigo, Tipo, Corpo);
                _ ->
                    responder(Cliente, 400,
                              "application/json; charset=utf-8",
                              erro_json("Requisição malformada."))
            end;
        {error, _Motivo} ->
            ok
    end,
    gen_tcp:close(Cliente).

%% Lê até o fim dos cabeçalhos (\r\n\r\n) ou o limite de segurança.
ler_requisicao(_Cliente, Acumulado) when byte_size(Acumulado) > 65536 ->
    {ok, Acumulado};
ler_requisicao(Cliente, Acumulado) ->
    case binary:match(Acumulado, <<"\r\n\r\n">>) of
        {_, _} ->
            {ok, Acumulado};
        nomatch ->
            case gen_tcp:recv(Cliente, 0, 5000) of
                {ok, Trecho} ->
                    ler_requisicao(Cliente,
                                   <<Acumulado/binary, Trecho/binary>>);
                {error, Motivo} ->
                    {error, Motivo}
            end
    end.

responder(Cliente, Codigo, Tipo, Corpo) ->
    CorpoBinario = unicode:characters_to_binary(Corpo),
    Cabecalho = io_lib:format(
                  "HTTP/1.1 ~p ~s\r\n"
                  "Content-Type: ~s\r\n"
                  "Content-Length: ~p\r\n"
                  "Connection: close\r\n\r\n",
                  [Codigo, texto_status(Codigo), Tipo,
                   byte_size(CorpoBinario)]),
    gen_tcp:send(Cliente, [Cabecalho, CorpoBinario]).

texto_status(200) -> "OK";
texto_status(400) -> "Bad Request";
texto_status(404) -> "Not Found";
texto_status(405) -> "Method Not Allowed";
texto_status(_) -> "Erro".

%% ------------------------------------------------------------------
%% Rotas
%% ------------------------------------------------------------------

rotear("GET", Alvo) ->
    {Caminho, Parametros} = analisar_alvo(Alvo),
    case Caminho of
        "/" ->
            {200, "text/html; charset=utf-8", pagina_inicial()};
        "/api/estacionaria" ->
            rota_estacionaria(Parametros);
        "/api/ruina" ->
            rota_ruina(Parametros);
        "/api/fila" ->
            rota_fila(Parametros);
        "/api/poisson" ->
            rota_poisson(Parametros);
        "/api/grafico.svg" ->
            {200, "image/svg+xml; charset=utf-8",
             ara342_svg:gerar_grafico_svg()};
        _ ->
            {404, "application/json; charset=utf-8",
             erro_json("Rota desconhecida: " ++ Caminho)}
    end;
rotear(_Metodo, _Alvo) ->
    {405, "application/json; charset=utf-8",
     erro_json("Método não permitido: use GET.")}.

erro_json(Mensagem) ->
    ara342_json:objeto([{"erro", ara342_json:texto(Mensagem)}]).

json_ok(Pares) ->
    {200, "application/json; charset=utf-8", ara342_json:objeto(Pares)}.

json_erro(Mensagem) ->
    {400, "application/json; charset=utf-8", erro_json(Mensagem)}.

rota_estacionaria(Parametros) ->
    case parametro(Parametros, "exemplo") of
        undefined ->
            json_erro("Parâmetro 'exemplo' é obrigatório.");
        Exemplo ->
            case ara342_markov:exemplo(Exemplo) of
                {error, _} ->
                    json_erro("Exemplo desconhecido: " ++ Exemplo
                              ++ ". Disponíveis: clima, ehrenfest.");
                {ok, Nomes, P, _Inicial} ->
                    Pi = ara342_markov:estacionaria(P),
                    json_ok([{"exemplo", ara342_json:texto(Exemplo)},
                             {"estados", ara342_json:lista_textos(Nomes)},
                             {"estacionaria",
                              ara342_json:lista_numeros(Pi)}])
            end
    end.

rota_ruina(Parametros) ->
    with_parametros(
      Parametros, ["capital", "meta", "p"],
      fun([CapitalTxt, MetaTxt, PTxt]) ->
              case {ara342_util:ler_inteiro(CapitalTxt),
                    ara342_util:ler_inteiro(MetaTxt),
                    ara342_util:ler_numero(PTxt)} of
                  {{ok, Capital}, {ok, Meta}, {ok, P}}
                    when Capital > 0, Meta > Capital, P > 0.0, P < 1.0 ->
                      {Sucesso, Duracao} =
                          ara342_markov:ruina_formulas(Capital, Meta, P),
                      json_ok(
                        [{"capital", ara342_json:numero(Capital)},
                         {"meta", ara342_json:numero(Meta)},
                         {"p", ara342_json:numero(P)},
                         {"probabilidade_sucesso",
                          ara342_json:numero(Sucesso)},
                         {"duracao_media", ara342_json:numero(Duracao)}]);
                  _ ->
                      json_erro("Parâmetros inválidos: espera-se "
                                "0 < capital < meta e 0 < p < 1.")
              end
      end).

rota_fila(Parametros) ->
    with_parametros(
      Parametros, ["lambda", "mu"],
      fun([LambdaTxt, MuTxt]) ->
              case {ara342_util:ler_numero(LambdaTxt),
                    ara342_util:ler_numero(MuTxt)} of
                  {{ok, Lambda}, {ok, Mu}} ->
                      case ara342_filas:mm1(Lambda, Mu) of
                          {ok, Fila} ->
                              json_ok(
                                [{"lambda", ara342_json:numero(Lambda)},
                                 {"mu", ara342_json:numero(Mu)},
                                 {"rho",
                                  ara342_json:numero(maps:get(rho, Fila))},
                                 {"p0",
                                  ara342_json:numero(maps:get(p0, Fila))},
                                 {"l",
                                  ara342_json:numero(maps:get(l, Fila))},
                                 {"lq",
                                  ara342_json:numero(maps:get(lq, Fila))},
                                 {"w",
                                  ara342_json:numero(maps:get(w, Fila))},
                                 {"wq",
                                  ara342_json:numero(maps:get(wq, Fila))}]);
                          {error, fila_instavel} ->
                              json_erro("Fila instável: lambda deve ser "
                                        "menor que mu.");
                          {error, _} ->
                              json_erro("As taxas devem ser positivas.")
                      end;
                  _ ->
                      json_erro("Parâmetros 'lambda' e 'mu' devem ser "
                                "números.")
              end
      end).

rota_poisson(Parametros) ->
    with_parametros(
      Parametros, ["taxa", "tempo"],
      fun([TaxaTxt, TempoTxt]) ->
              case {ara342_util:ler_numero(TaxaTxt),
                    ara342_util:ler_numero(TempoTxt)} of
                  {{ok, Taxa}, {ok, Tempo}}
                    when Taxa > 0.0, Tempo > 0.0 ->
                      {Contagem, _Chegadas, IntervaloMedio} =
                          ara342_poisson:simular(Taxa, Tempo, {342, 4, 1}),
                      json_ok(
                        [{"taxa", ara342_json:numero(Taxa)},
                         {"tempo", ara342_json:numero(Tempo)},
                         {"chegadas", ara342_json:numero(Contagem)},
                         {"esperado", ara342_json:numero(Taxa * Tempo)},
                         {"intervalo_medio",
                          ara342_json:numero(IntervaloMedio)}]);
                  _ ->
                      json_erro("Parâmetros 'taxa' e 'tempo' devem ser "
                                "números positivos.")
              end
      end).

%% Exige todos os parâmetros; o primeiro ausente vira 400.
with_parametros(Parametros, Nomes, Funcao) ->
    Valores = [parametro(Parametros, Nome) || Nome <- Nomes],
    case lists:member(undefined, Valores) of
        true ->
            Ausente = hd([Nome || {Nome, undefined}
                                  <- lists:zip(Nomes, Valores)]),
            json_erro("Parâmetro '" ++ Ausente ++ "' é obrigatório.");
        false ->
            Funcao(Valores)
    end.

pagina_inicial() ->
    Linhas =
        ["<!DOCTYPE html>",
         "<html lang=\"pt-BR\">",
         "<head><meta charset=\"utf-8\">",
         "<title>ARA 342 — Processos Estocásticos</title></head>",
         "<body style=\"font-family: monospace; background: #0d1117; "
         "color: #e6edf3; padding: 2em;\">",
         "<h1>ARA 342 — Processos Estocásticos em Erlang</h1>",
         "<p><em>\"O acaso, com memória curta.\"</em></p>",
         "<p>Cadeias de Markov, ruína do jogador, processo de Poisson,",
         "fila M/M/1 e Monte Carlo determinístico.</p>",
         "<h2>API</h2>",
         "<ul>",
         "<li><a href=\"/api/estacionaria?exemplo=clima\">"
         "/api/estacionaria?exemplo=clima</a></li>",
         "<li><a href=\"/api/ruina?capital=5&amp;meta=10&amp;p=0.5\">"
         "/api/ruina?capital=5&amp;meta=10&amp;p=0.5</a></li>",
         "<li><a href=\"/api/fila?lambda=2&amp;mu=3\">"
         "/api/fila?lambda=2&amp;mu=3</a></li>",
         "<li><a href=\"/api/poisson?taxa=2&amp;tempo=10\">"
         "/api/poisson?taxa=2&amp;tempo=10</a></li>",
         "<li><a href=\"/api/grafico.svg\">/api/grafico.svg</a></li>",
         "</ul>",
         "<img src=\"/api/grafico.svg\" "
         "alt=\"Distribuições estacionárias\">",
         "<p>Feito por allyxzs.</p>",
         "</body></html>"],
    lists:flatten([[Linha, "\n"] || Linha <- Linhas]).

%% ------------------------------------------------------------------
%% URL: caminho, consulta e percent-encoding
%% ------------------------------------------------------------------

analisar_alvo(Alvo) ->
    case string:split(Alvo, "?", all) of
        [Caminho] ->
            {Caminho, []};
        [Caminho, Consulta | _] ->
            Pares = [case string:split(Trecho, "=", all) of
                         [Nome, Valor] ->
                             {decodificar(Nome), decodificar(Valor)};
                         [Nome] ->
                             {decodificar(Nome), ""}
                     end || Trecho <- string:split(Consulta, "&", all),
                            Trecho =/= ""],
            {Caminho, Pares}
    end.

parametro(Parametros, Nome) ->
    case lists:keyfind(Nome, 1, Parametros) of
        {Nome, Valor} -> Valor;
        false -> undefined
    end.

decodificar(Texto) ->
    decodificar(Texto, []).

decodificar([], Bytes) ->
    unicode:characters_to_list(list_to_binary(lists:reverse(Bytes)));
decodificar([$%, A, B | Resto], Bytes) ->
    case {valor_hex(A), valor_hex(B)} of
        {{ok, Alto}, {ok, Baixo}} ->
            decodificar(Resto, [Alto * 16 + Baixo | Bytes]);
        _ ->
            decodificar([A, B | Resto], [$% | Bytes])
    end;
decodificar([$+ | Resto], Bytes) ->
    decodificar(Resto, [$\s | Bytes]);
decodificar([C | Resto], Bytes) when C < 128 ->
    decodificar(Resto, [C | Bytes]);
decodificar([C | Resto], Bytes) ->
    %% Caractere não-ASCII cru na URL: entra como seus bytes UTF-8.
    Utf8 = binary_to_list(unicode:characters_to_binary([C])),
    decodificar(Resto, lists:reverse(Utf8) ++ Bytes).

valor_hex(C) when C >= $0, C =< $9 -> {ok, C - $0};
valor_hex(C) when C >= $a, C =< $f -> {ok, C - $a + 10};
valor_hex(C) when C >= $A, C =< $F -> {ok, C - $A + 10};
valor_hex(_) -> error.
