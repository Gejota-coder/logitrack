# 🌿 LogiTrack — Gestão de Ocorrências Logísticas | Suzano

Sistema SaaS completo para gestão de ocorrências logísticas de transportadoras parceiras da Suzano S.A.

---

## 🚀 Como rodar

### Versão standalone (HTML puro)
```bash
# Abra diretamente no navegador:
open index.html
```

### Versão Next.js (para produção com Supabase)
```bash
# 1. Instale dependências
npm install

# 2. Configure variáveis de ambiente
cp .env.example .env.local
# Edite .env.local com suas credenciais do Supabase

# 3. Rode o banco (SQL abaixo)

# 4. Inicie o servidor de desenvolvimento
npm run dev

# 5. Acesse http://localhost:3000
```

---

## 🔑 Credenciais de demonstração

| E-mail | Senha | Perfil |
|--------|-------|--------|
| admin@suzano.com.br | senha123 | Administrador |
| trans@logistica.com | senha123 | Transportadora |
| transnorte@norte.com | senha123 | Transportadora |

---

## 🗄️ Script SQL — Supabase

Execute no SQL Editor do Supabase:

```sql
-- ──────────────────────────────────────────
-- LogiTrack — Schema Supabase
-- ──────────────────────────────────────────

-- Tabela de transportadoras
CREATE TABLE transportadoras (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  nome VARCHAR(255) NOT NULL,
  cnpj VARCHAR(18) UNIQUE,
  email VARCHAR(255),
  telefone VARCHAR(20),
  ativo BOOLEAN DEFAULT true,
  created_at TIMESTAMPTZ DEFAULT NOW()
);

-- Tabela de usuários (extende auth.users do Supabase)
CREATE TABLE users (
  id UUID PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
  nome VARCHAR(255) NOT NULL,
  email VARCHAR(255) NOT NULL,
  role VARCHAR(20) DEFAULT 'transportadora' CHECK (role IN ('admin', 'transportadora')),
  transportadora_id UUID REFERENCES transportadoras(id),
  created_at TIMESTAMPTZ DEFAULT NOW()
);

-- Tabela de ocorrências
CREATE TABLE ocorrencias (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  numero SERIAL UNIQUE,
  pedido_nf VARCHAR(100) NOT NULL,
  tipo VARCHAR(50) NOT NULL CHECK (tipo IN ('Atraso','Avaria','Extravio','Outros')),
  status VARCHAR(50) DEFAULT 'Aberto' CHECK (status IN ('Aberto','Em análise','Resolvido')),
  descricao TEXT NOT NULL,
  data_ocorrencia DATE DEFAULT CURRENT_DATE,
  transportadora_id UUID NOT NULL REFERENCES transportadoras(id),
  criado_por UUID NOT NULL REFERENCES users(id),
  created_at TIMESTAMPTZ DEFAULT NOW(),
  updated_at TIMESTAMPTZ DEFAULT NOW()
);

-- Tabela de comentários
CREATE TABLE comentarios (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  ocorrencia_id UUID NOT NULL REFERENCES ocorrencias(id) ON DELETE CASCADE,
  autor_id UUID NOT NULL REFERENCES users(id),
  texto TEXT NOT NULL,
  created_at TIMESTAMPTZ DEFAULT NOW()
);

-- Tabela de anexos
CREATE TABLE anexos (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  ocorrencia_id UUID NOT NULL REFERENCES ocorrencias(id) ON DELETE CASCADE,
  nome_arquivo VARCHAR(255) NOT NULL,
  url TEXT NOT NULL,
  tamanho INTEGER,
  tipo_mime VARCHAR(100),
  created_at TIMESTAMPTZ DEFAULT NOW()
);

-- Índices para performance
CREATE INDEX idx_ocorrencias_status ON ocorrencias(status);
CREATE INDEX idx_ocorrencias_transportadora ON ocorrencias(transportadora_id);
CREATE INDEX idx_ocorrencias_tipo ON ocorrencias(tipo);
CREATE INDEX idx_ocorrencias_data ON ocorrencias(data_ocorrencia DESC);
CREATE INDEX idx_comentarios_ocorrencia ON comentarios(ocorrencia_id);

-- Trigger para atualizar updated_at
CREATE OR REPLACE FUNCTION update_updated_at()
RETURNS TRIGGER AS $$
BEGIN NEW.updated_at = NOW(); RETURN NEW; END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER ocorrencias_updated_at
BEFORE UPDATE ON ocorrencias
FOR EACH ROW EXECUTE FUNCTION update_updated_at();

-- ──────────────────────────────────────────
-- Row Level Security (RLS)
-- ──────────────────────────────────────────

ALTER TABLE ocorrencias ENABLE ROW LEVEL SECURITY;
ALTER TABLE comentarios ENABLE ROW LEVEL SECURITY;
ALTER TABLE anexos ENABLE ROW LEVEL SECURITY;

-- Transportadoras veem apenas suas próprias ocorrências
CREATE POLICY "transportadora_own" ON ocorrencias
  FOR ALL USING (
    auth.uid() IN (
      SELECT u.id FROM users u WHERE u.transportadora_id = ocorrencias.transportadora_id
    )
  );

-- Admins veem tudo
CREATE POLICY "admin_all" ON ocorrencias
  FOR ALL USING (
    auth.uid() IN (SELECT id FROM users WHERE role = 'admin')
  );

-- Mesma lógica para comentários
CREATE POLICY "comentarios_own" ON comentarios
  FOR ALL USING (
    auth.uid() IN (
      SELECT u.id FROM users u
      JOIN ocorrencias o ON o.transportadora_id = u.transportadora_id
      WHERE o.id = comentarios.ocorrencia_id
    ) OR auth.uid() IN (SELECT id FROM users WHERE role = 'admin')
  );

-- ──────────────────────────────────────────
-- Dados de seed (demo)
-- ──────────────────────────────────────────

INSERT INTO transportadoras (nome, cnpj, email) VALUES
  ('Rápido Transportes Ltda.', '12.345.678/0001-99', 'contato@rapido.com'),
  ('TransBrasil Logística', '98.765.432/0001-11', 'contato@transbrasil.com'),
  ('Sul Express Cargas', '55.444.333/0001-22', 'contato@sulexpress.com'),
  ('Norte Logística S.A.', '11.222.333/0001-44', 'contato@nortelogistica.com');
```

---

## 🌐 Deploy no Vercel

### Método 1 — Deploy direto (HTML standalone)
```bash
# Instale Vercel CLI
npm i -g vercel

# Deploy
vercel --prod
```

### Método 2 — Next.js com Supabase
```bash
# 1. Faça push para GitHub
git init && git add . && git commit -m "feat: LogiTrack inicial"
git remote add origin https://github.com/seu-usuario/logitrack.git
git push -u origin main

# 2. Importe no Vercel
# → vercel.com/new → Import from GitHub

# 3. Configure variáveis de ambiente no painel Vercel:
#    NEXT_PUBLIC_SUPABASE_URL=https://xxxx.supabase.co
#    NEXT_PUBLIC_SUPABASE_ANON_KEY=eyJ...
#    SUPABASE_SERVICE_ROLE_KEY=eyJ... (apenas server-side)
```

---

## 📁 Estrutura de pastas (Next.js)

```
logitrack/
├── index.html              ← Versão standalone completa
├── README.md
├── .env.example
│
├── app/                    ← Next.js App Router
│   ├── layout.tsx
│   ├── page.tsx            ← Redirect para /dashboard
│   ├── (auth)/
│   │   ├── login/page.tsx
│   │   └── register/page.tsx
│   ├── dashboard/page.tsx
│   ├── ocorrencias/
│   │   ├── page.tsx
│   │   └── [id]/page.tsx
│   ├── nova/page.tsx
│   └── admin/page.tsx
│
├── api/                    ← API Routes
│   ├── ocorrencias/
│   │   ├── route.ts        ← GET, POST
│   │   └── [id]/route.ts   ← GET, PATCH, DELETE
│   ├── comentarios/route.ts
│   └── uploads/route.ts
│
├── components/
│   ├── Sidebar.tsx
│   ├── KpiCard.tsx
│   ├── OcorrenciasTable.tsx
│   ├── DetailModal.tsx
│   └── ui/
│       ├── Badge.tsx
│       ├── Button.tsx
│       └── Toast.tsx
│
├── lib/
│   ├── supabase.ts         ← Cliente Supabase
│   └── auth.ts             ← Helpers de autenticação
│
└── types/
    └── index.ts            ← TypeScript types
```

---

## ⚙️ Variáveis de ambiente

```env
# .env.local
NEXT_PUBLIC_SUPABASE_URL=https://seu-projeto.supabase.co
NEXT_PUBLIC_SUPABASE_ANON_KEY=eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9...
SUPABASE_SERVICE_ROLE_KEY=eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9...
NEXT_PUBLIC_APP_URL=https://logitrack.vercel.app
```

---

## 📦 Funcionalidades implementadas

- ✅ Autenticação (login / cadastro / recuperação)
- ✅ Perfis: Admin e Transportadora
- ✅ Dashboard com KPIs e gráficos
- ✅ Abertura de ocorrências com upload de arquivos
- ✅ Listagem com filtros (status, tipo, data, busca)
- ✅ Detalhes com histórico/timeline
- ✅ Comentários por ocorrência
- ✅ Alteração de status (admin)
- ✅ Painel administrativo com visão completa
- ✅ Notificações visuais (toast)
- ✅ Loading states
- ✅ Proteção de rotas
- ✅ Design responsivo mobile/desktop
- ✅ Identidade visual Suzano (verde, terroso, teal)

---

## 🎨 Paleta de cores Suzano

| Token | Hex | Uso |
|-------|-----|-----|
| `--suzano-green` | `#1a6b3c` | Cor principal, CTAs |
| `--suzano-green-light` | `#2d8f55` | Hover states |
| `--suzano-earth` | `#8b6914` | Status "Aberto" |
| `--suzano-teal` | `#0d4f6e` | Status "Em análise" |
| `--suzano-orange` | `#e07b2a` | Tipo "Atraso" |
| `--suzano-red` | `#c0392b` | Tipo "Avaria", erros |

---

## 🤝 Desenvolvido para Suzano S.A.

LogiTrack é um produto SaaS interno desenvolvido para gerenciar o ciclo de vida de ocorrências logísticas, desde o registro pela transportadora até a resolução pela equipe Suzano.

**Versão:** 1.0.0  
**Stack:** HTML/CSS/JS (standalone) | Next.js + Supabase (produção)  
**Deploy:** Vercel  
