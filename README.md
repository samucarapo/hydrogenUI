# Hydrogen UI

Biblioteca de interface gráfica desenvolvida em Luau para scripts do Roblox, baseada no **Rayfield Interface Suite**.

- **Projeto original:** Rayfield Interface Suite
- **Copyright original:** © 2023 Sirius Software Ltd.
- **Licença original:** Apache License 2.0
- **Modificado e mantido por:** [samucarapo](https://github.com/samucarapo)

## Estrutura do repositório

```text
hydrogenUI/
├── Hydrogen_ui.lua
├── assets/
└── LICENSE
```

- `Hydrogen_ui.lua` — código-fonte principal da biblioteca.
- `assets/` — sprites, imagens e outros recursos gráficos utilizados pela interface.
- `LICENSE` — termos da licença Apache 2.0.

## Instalação e uso

Carregue a biblioteca diretamente pelo GitHub:

```lua
local Hydrogen = loadstring(game:HttpGet(
    "https://raw.githubusercontent.com/samucarapo/hydrogenUI/main/Hydrogen_ui.lua"
))()

local Window = Hydrogen:CreateWindow({
    Name = "Hydrogen UI",
    LoadingTitle = "Hydrogen UI",
    LoadingSubtitle = "Modification by samucarapo",
    Theme = "Hydrogen",

    ConfigurationSaving = {
        Enabled = true,
        FolderName = "HydrogenUI",
        FileName = "Config",
    },

    KeySystem = false,
})

local Tab = Window:CreateTab("Main", 0)

Tab:CreateButton({
    Name = "Notificar",

    Callback = function()
        Hydrogen:Notify({
            Title = "Hydrogen UI",
            Content = "Pronto.",
            Duration = 3,
        })
    end,
})
```

## Temas disponíveis

A biblioteca disponibiliza os seguintes temas:

- `Default`
- `Hydrogen`
- `Ocean`
- `Light`
- `Amethyst`
- `DarkBlue`

Para selecionar um tema, utilize a propriedade `Theme` durante a criação da janela.

## Configurações globais

O Hydrogen UI oferece configurações globais acessíveis por `getgenv()`:

| Variável | Descrição |
|---|---|
| `HYDROGEN_SECURE` | Silencia logs e restringe o carregamento de assets remotos. |
| `HYDROGEN_ASSET_ID` | Define um ID alternativo para o container da interface. |
| `DISABLE_HYDROGEN_REQUESTS` | Desativa o download automático de assets para o sistema de arquivos. |
| `HYDROGEN_ASSETS` | Permite sobrescrever URIs de assets específicos por meio de uma tabela. |

Essas configurações são opcionais e dependem do ambiente de execução.

## Modificações em relação ao Rayfield

O Hydrogen UI preserva a estrutura e a API de utilização do projeto original, introduzindo modificações próprias:

- **Identidade visual:** adaptação da identidade, nomenclatura e tema para Hydrogen UI.
- **Armazenamento:** diretório de configurações próprio (`HydrogenUI/`) e extensão de arquivo `.hdui`.
- **Assets:** prioridade para carregamento de recursos do repositório `samucarapo/hydrogenUI`, com fallback para o repositório original.
- **Código:** remoção de telemetria externa e integrações auxiliares consideradas desnecessárias.
- **Configuração:** implementação de flags globais específicas para controlar o comportamento da biblioteca.

## Licença

Este projeto utiliza a **Apache License, Version 2.0**, mantendo os termos aplicáveis ao código derivado do Rayfield Interface Suite.

Consulte o arquivo [`LICENSE`](LICENSE) para acessar o texto completo da licença.

Os créditos e avisos de copyright do projeto original devem ser preservados conforme os termos da licença.
