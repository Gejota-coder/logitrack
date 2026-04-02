# 🚛 LogiTrack v2 — Gestão Logística Completa | Suzano S.A.

Sistema SaaS completo para rastreamento de pedidos e gestão de ocorrências logísticas, com portais dedicados para clientes, transportadoras e administradores.

---

## ✨ O que há de novo na v2

| Recurso | v1 | v2 |
|---------|----|----|
| Página pública de rastreamento | ❌ | ✅ |
| Portal do cliente | ❌ | ✅ |
| Painel da transportadora (update de status) | ❌ | ✅ |
| Tracking com timeline visual | ❌ | ✅ |
| Criação de pedidos (admin) | ❌ | ✅ |
| Indicador de SLA automático | ❌ | ✅ |
| 3 tipos de usuário | ❌ | ✅ |
| Gráfico de performance por transportadora | ❌ | ✅ |

---

## 🚀 Como rodar

### Versão standalone (sem backend)
```bash
# Abra direto no navegador — zero dependências:
open index.html   # ou logitrack.html
```

### Versão Next.js + Supabase (produção)
```bash
# 1. Clone e instale
npm install

# 2. Configure variáveis de ambiente
cp .env.example .env.local
# Preencha com suas credenciais do Supabase

# 3. Execute o schema no Supabase SQL Editor
# → Use schema_v2.sql

# 4. Rode localmente
npm run dev
# Acesse http://localhost:3000
```

---

## 🔑 Credenciais de demonstração

| E-mail | Senha | Perfil | Acesso |
|--------|-------|--------|--------|
| admin@suzano.com.br | senha123 | Administrador | Painel completo + criação de pedidos |
| trans@logistica.com | senha123 | Transportadora | Rápido Transportes — atualiza status |
| transnorte@norte.com | senha123 | Transportadora | Norte Logística |
| cliente@empresa.com | senha123 | Cliente | Visualiza apenas seus pedidos |

**Rastreamento público:** acesse sem login pela tela inicial. Códigos de teste: `LT-2024-00142`, `NF-45124`

---

## 👤 Fluxo por tipo de usuário

### 🔍 Rastreio público (sem login)
1. Acesse a página inicial
2. Digite o código de rastreio ou número da NF
3. Veja status atual, timeline de eventos e SLA

### 👤 Cliente
- Login → Dashboard com KPIs
- "Meus Pedidos" → cards visuais com progresso
- Clique em qualquer pedido → timeline completa

### 🚚 Transportadora
- Login → Dashboard com seus pedidos
- "Atualizar Status" → selecione o pedido → informe status, localização e comprovante
- "Nova Ocorrência" → registre atrasos, avarias e extravios

### 🛡️ Administrador
- Visão completa de todos os pedidos e transportadoras
- "Novo Pedido" → crie pedidos e atribua transportadoras
- "Painel Admin" → KPIs globais, gráfico de performance, SLA por transportadora
- Altere status e transportadora de qualquer pedido
- Gerencie ocorrências e resolva tickets

---

## 📊 Indicador de SLA

O sistema calcula automaticamente o status de SLA de cada pedido:

| Cor | Significado |
|-----|-------------|
| 🟢 Verde | No prazo (>25% do tempo restante) |
| 🟡 Amarelo | Atenção (≤25% do tempo restante) |
| 🔴 Vermelho | Atrasado (prazo vencido) |

---

## 🗄️ Schema do banco (v2)

### Tabelas principais
```
transportadoras     — cadastro de transportadoras
users               — clientes, transportadoras e admins
pedidos             — pedidos com rastreio
status_updates      — histórico de eventos de cada pedido
ocorrencias         — atrasos, avarias, extravios
comentarios         — histórico de ocorrências
anexos              — comprovantes e documentos
```

### Funções e triggers
- `generate_pedido_codigo()` — código automático LT-YYYY-NNNNN
- `fn_pedido_status_event()` — registra evento no histórico ao mudar status
- `fn_check_sla()` — identifica pedidos com SLA vencido
- `public_track_pedido(codigo)` — RPC pública para rastreio sem login

Execute `schema_v2.sql` no SQL Editor do Supabase.

---

## 🌐 Deploy no Vercel

### HTML standalone
```bash
npm i -g vercel
vercel --prod
```

### Next.js com Supabase
```bash
# 1. Push para GitHub
git init && git add . && git commit -m "feat: LogiTrack v2"
git remote add origin https://github.com/seu-usuario/logitrack.git
git push -u origin main

# 2. Import no Vercel → vercel.com/new

# 3. Configure as variáveis de ambiente:
NEXT_PUBLIC_SUPABASE_URL=https://xxxx.supabase.co
NEXT_PUBLIC_SUPABASE_ANON_KEY=eyJ...
SUPABASE_SERVICE_ROLE_KEY=eyJ...
NEXT_PUBLIC_APP_URL=https://logitrack.vercel.app
```

---

## ⚙️ Variáveis de ambiente

```env
NEXT_PUBLIC_SUPABASE_URL=https://seu-projeto.supabase.co
NEXT_PUBLIC_SUPABASE_ANON_KEY=eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9...
SUPABASE_SERVICE_ROLE_KEY=eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9...
NEXT_PUBLIC_APP_URL=https://logitrack.vercel.app
```

---

## 📁 Estrutura Next.js (produção)

```
logitrack/
├── logitrack.html          ← Versão standalone completa (este arquivo)
├── schema_v2.sql           ← Schema Supabase completo
├── README.md
│
├── app/
│   ├── layout.tsx
│   ├── page.tsx            ← Redireciona para /track ou /dashboard
│   ├── track/page.tsx      ← Rastreio público
│   ├── (auth)/login/page.tsx
│   ├── dashboard/page.tsx
│   ├── pedidos/
│   │   ├── page.tsx
│   │   └── [id]/page.tsx
│   ├── meus-pedidos/page.tsx
│   ├── nova-ocorrencia/page.tsx
│   ├── novo-pedido/page.tsx
│   ├── update-status/page.tsx
│   └── admin/page.tsx
│
├── components/
│   ├── Sidebar.tsx
│   ├── TrackTimeline.tsx
│   ├── PedidoCard.tsx
│   ├── SlaIndicator.tsx
│   ├── KpiCard.tsx
│   └── ui/...
│
└── lib/
    ├── supabase.ts
    ├── auth.ts
    └── sla.ts
```

---

## 🎨 Paleta de cores

| Token | Hex | Uso |
|-------|-----|-----|
| `--green` | `#1a6b3c` | Cor principal, CTAs |
| `--teal` | `#0d4f6e` | Admin, status Em análise |
| `--purple` | `#6d28d9` | Clientes, Saiu para entrega |
| `--orange` | `#e07b2a` | Em transporte, alertas |
| `--red` | `#c0392b` | Erros, avarias, atrasos |

---

## 📦 Funcionalidades completas

### Rastreamento
- ✅ Página pública — sem login necessário
- ✅ Busca por código de rastreio ou NF
- ✅ Timeline visual de eventos
- ✅ Indicador de SLA (no prazo / atenção / atrasado)
- ✅ Histórico completo com localização

### Pedidos
- ✅ Criação pelo admin com atribuição de transportadora
- ✅ Listagem com filtros (status, transportadora, SLA)
- ✅ Cards visuais para clientes
- ✅ Modal de detalhes com timeline

### Transportadoras
- ✅ Painel de pedidos atribuídos
- ✅ Atualização de status com localização e observações
- ✅ Upload de comprovante de entrega
- ✅ Registro de ocorrências

### Ocorrências
- ✅ Tipos: Atraso, Avaria, Extravio, Outros
- ✅ Histórico de comentários
- ✅ Upload de anexos
- ✅ Controle de status pelo admin

### Dashboard & Analytics
- ✅ KPIs por perfil de usuário
- ✅ Gráfico de volume de movimentações (7 dias)
- ✅ Donut chart de status
- ✅ Gráfico de performance por transportadora
- ✅ SLA em barra por transportadora

---

## 🤝 Desenvolvido para Suzano S.A.

**Versão:** 2.0.0  
**Stack:** HTML/CSS/JS (standalone) | Next.js + Supabase + Tailwind (produção)  
**Deploy:** Vercel
