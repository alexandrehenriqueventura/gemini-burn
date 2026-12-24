# Gemini Burn para Windows 11

Widget flutuante nativo para **Windows 11** usando **Edge WebView2** (embutido no sistema) + **ícone na bandeja (System Tray)**, com o mesmo visual do widget Extra Large do macOS — incluindo os 4 KPIs, Context Window, Quotas (5h e Semanal) e **barras clicáveis dos últimos 7 dias**.

## Recursos
- **Janela flutuante sem bordas** (arraste pela barra superior `Gemini Burn`).
- **Barras clicáveis nos últimos 7 dias:** clique em qualquer dia para inspecionar tokens, entrada/saída, custo e cota daquele dia; clique novamente ou em **Hoje** para voltar ao modo ao vivo.
- **Ícone na bandeja (System Tray):** Mostrar/Ocultar, *Sempre no topo*, *Iniciar com o Windows* (Registro `HKCU\...\Run`) e *Abrir no Navegador*.
- **Zero configuração:** lê automaticamente os logs locais do Antigravity (`%USERPROFILE%\.gemini\*\brain`).

## Como executar a partir do código (Windows 11)
```powershell
cd GeminiBurnWin
python -m pip install -r requirements.txt
python app.py
```

## Como gerar o `GeminiBurn.exe`
```powershell
cd GeminiBurnWin
.\build.ps1
```
O executável standalone será gerado em `GeminiBurnWin\dist\GeminiBurn.exe`.

> O repositório também inclui um workflow no GitHub Actions (`.github/workflows/build-windows.yml`) que gera o `GeminiBurn.exe` automaticamente no runner `windows-latest`.
