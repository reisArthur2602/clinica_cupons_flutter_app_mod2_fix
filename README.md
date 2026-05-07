# Clínica Cupons (Flutter)

Este ZIP traz o código do app (Flutter) com:
- Login (CPF/senha)
- Cadastro
- Lista de cupons
- Ativar cupom

## Como usar (Hostinger / Windows)
1) Crie um projeto Flutter:
   - `flutter create clinica_cupons_app`
2) Copie **a pasta `lib/`** e o **`pubspec.yaml`** deste ZIP para dentro do projeto criado (substitua).
3) Rode:
   - `flutter pub get`
   - `flutter run`

## API
Em `lib/api.dart`:
`https://cupons.centroclinicomaster.com.br/back/api`

**Importante:** por compatibilidade com Hostinger, este app envia o token na URL:
`?token=SEU_TOKEN`
