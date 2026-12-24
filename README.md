# Hydrogen UI

Biblioteca de interface gráfica em Luau para scripts no Roblox, derivada do **Rayfield Interface Suite** [cite: 2, 4].

- **Trabalho original:** Copyright 2023 Sirius Software Ltd. (Apache License, Version 2.0) [cite: 4]
- **Modificação:** `samucarapo` [cite: 4]

## Estrutura do repositório

- `Hydrogen_ui.lua` — código-fonte principal da biblioteca [cite: 4]
- `assets/` — sprites e imagens PNG utilizadas pela interface [cite: 4]
- `LICENSE` — licença Apache-2.0 do projeto original

## Uso rápido

```lua
local Hydrogen = loadstring(game:HttpGet("https://raw.githubusercontent.com/samucarapo/hydrogenUI/main/Hydrogen_ui.lua"))()

local Window = Hydrogen:CreateWindow({
	Name = "Hydrogen UI",
	LoadingTitle = "Hydrogen UI",
	LoadingSubtitle = "modification by samucarapo",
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

- `Default`
- `Hydrogen`
- `Ocean`
- `Light`
- `Amethyst`
- `DarkBlue`

## Flags globais (`getgenv`)

- `HYDROGEN_SECURE` — silencia logs e restringe carregamento de assets remotos [cite: 4]
- `HYDROGEN_ASSET_ID` — define um ID alternativo para o container da UI [cite: 4]
- `DISABLE_HYDROGEN_REQUESTS` — desativa o download automático de assets para o sistema de arquivos [cite: 4]
- `HYDROGEN_ASSETS` — tabela opcional para sobrescrever URIs de assets específicos [cite: 4]

## Alterações em relação ao Rayfield

- Identidade, pastas (`HydrogenUI/`) e extensão de configuração (`.hdui`) adaptadas para o Hydrogen UI [cite: 4].
- Prioridade de carregamento de `assets/` e `icons.lua` a partir de `samucarapo/hydrogenUI`, com fallback para o repositório original [cite: 4].
- Remoção de telemetria externa e integrações auxiliares não necessárias no fork [cite: 3, 4].

## Licença

Este projeto é distribuído sob a **Apache License, Version 2.0**. Consulte o arquivo `LICENSE` para os termos completos.
