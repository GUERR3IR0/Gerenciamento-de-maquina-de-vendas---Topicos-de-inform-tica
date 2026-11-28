module Verifier
    ( verificarCaso
    , executarSuite
    , gerarTestesNegativos
    , coberturaEstados
    , coberturaTransicoes
    ) where

import Data.List (nub)
import FSM (executarTransicao)
import Types

verificarCaso :: ([Evento] -> Maybe Estado) -> CasoDeTeste -> ResultadoExecucao
verificarCaso executarSUT caso =
    ResultadoExecucao
        { casoResultado = caso
        , estadoObtidoResultado = obtido
        , passouResultado = obtido == estadoEsperadoCaso caso
        }
  where
    obtido = executarSUT (eventosCaso caso)

executarSuite :: ([Evento] -> Maybe Estado) -> [CasoDeTeste] -> [ResultadoExecucao]
executarSuite executarSUT = map (verificarCaso executarSUT)

gerarTestesNegativos :: FSM -> [CasoDeTeste]
gerarTestesNegativos fsm =
    [ CasoDeTeste
        { descricaoCaso = "Rejeitar " ++ show evento ++ " em " ++ show estado
        , eventosCaso = caminho ++ [evento]
        , estadoEsperadoCaso = Nothing
        }
    | (estado, caminho) <- caminhosAteEstados fsm
    , evento <- nub (eventosFSM fsm)
    , executarTransicao fsm estado evento == Nothing
    ]

caminhosAteEstados :: FSM -> [(Estado, [Evento])]
caminhosAteEstados fsm = buscar [inicial] [(inicial, [])]
  where
    inicial = estadoInicialFSM fsm
    buscar _ [] = []
    buscar visitados ((estado, caminho):fila) =
        let novos =
                [ (destino, caminho ++ [evento])
                | destino <- nub
                    [destinoTransicao t | t <- transicoesFSM fsm,
                     origemTransicao t == estado]
                , destino `notElem` visitados
                , evento <- take 1
                    [eventoTransicao t | t <- transicoesFSM fsm,
                     origemTransicao t == estado, destinoTransicao t == destino]
                ]
        in (estado, caminho) :
            buscar (visitados ++ map fst novos) (fila ++ novos)

coberturaEstados :: FSM -> [CasoDeTeste] -> Double
coberturaEstados _ [] = 0
coberturaEstados fsm casos =
    percentual (estadosFSM fsm)
        (concatMap (fst . percursoModelo fsm . eventosCaso) casos)

coberturaTransicoes :: FSM -> [CasoDeTeste] -> Double
coberturaTransicoes _ [] = 0
coberturaTransicoes fsm casos =
    percentual (transicoesFSM fsm)
        (concatMap (snd . percursoModelo fsm . eventosCaso) casos)

percursoModelo :: FSM -> [Evento] -> ([Estado], [Transicao])
percursoModelo fsm = percorrer (estadoInicialFSM fsm)
  where
    percorrer estado [] = ([estado], [])
    percorrer estado (evento:restantes) =
        case executarTransicao fsm estado evento of
            Nothing -> ([estado], [])
            Just destino ->
                let (estados, transicoes) = percorrer destino restantes
                in (estado : estados, Transicao estado evento destino : transicoes)

percentual :: Eq a => [a] -> [a] -> Double
percentual exigidos visitados =
    case nub exigidos of
        [] -> 100
        unicos ->
            100 * fromIntegral (length (filter (`elem` visitados) unicos))
                / fromIntegral (length unicos)
