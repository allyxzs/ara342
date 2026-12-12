%% -*- coding: utf-8 -*-
%% ara342_poisson.erl — processo de Poisson homogêneo.
%%
%% Chegadas com taxa λ: os tempos entre chegadas são exponenciais de
%% média 1/λ, e o número de chegadas em [0, t] tem média λt. A
%% simulação usa semente fixa (rand:seed) — mesmo resultado sempre,
%% byte a byte, como pede o padrão da família.

-module(ara342_poisson).

-export([simular/3, exponencial/1]).

%% {Contagem, TemposDasChegadas, IntervaloMedio} em [0, Tempo].
simular(Taxa, Tempo, Semente) ->
    rand:seed(exsss, Semente),
    Chegadas = gerar_chegadas(Taxa, Tempo, 0.0, []),
    Intervalos = intervalos([0.0 | Chegadas]),
    IntervaloMedio = case Intervalos of
                         [] -> 0.0;
                         _ -> lists:sum(Intervalos) / length(Intervalos)
                     end,
    {length(Chegadas), Chegadas, IntervaloMedio}.

gerar_chegadas(Taxa, Tempo, Agora, Acumuladas) ->
    Proxima = Agora + exponencial(Taxa),
    case Proxima =< Tempo of
        true -> gerar_chegadas(Taxa, Tempo, Proxima, [Proxima | Acumuladas]);
        false -> lists:reverse(Acumuladas)
    end.

intervalos([_Ultimo]) -> [];
intervalos([A, B | Resto]) -> [B - A | intervalos([B | Resto])].

%% Amostra exponencial de taxa Taxa por inversão: -ln(1-U)/λ.
exponencial(Taxa) ->
    -math:log(1.0 - rand:uniform()) / Taxa.
