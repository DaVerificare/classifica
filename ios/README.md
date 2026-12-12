# Classifica AI per iOS

Stessa app Android, in SwiftUI: 12 classifiche, 110 AI, filtri globali,
ricerca con classifica pertinente in cima, aggiornamento online ogni 48 ore
dallo stesso file `classifica-updates.json` usato da Android e dal sito.

## Stato
- Codice pronto e compilato automaticamente da GitHub Actions su macOS
  (simulatore, senza firma) a ogni modifica in `ios/`.
- Per installarla su iPhone veri e pubblicarla su App Store serve un account
  Apple Developer (99 $/anno) e la firma con i certificati dell'account:
  da lì si carica su TestFlight e poi App Store.
