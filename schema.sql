-- ══════════════════════════════════════════════════════════════
-- LogiTrack — Suzano S.A.
-- Script de criação do banco de dados no Supabase
-- Execute no SQL Editor: https://app.supabase.com → SQL Editor
-- ══════════════════════════════════════════════════════════════

-- ─── 1. TRANSPORTADORAS ────────────────────────────────────────
CREATE TABLE IF NOT EXISTS transportadoras (
  id              UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  nome            VARCHAR(255) NOT NULL,
  cnpj            VARCHAR(18)  UNIQUE,
  email           VARCHAR(255),
  telefone        VARCHAR(20),
  ativo           BOOLEAN DEFAULT true,
  created_at      TIMESTAMPTZ DEFAULT NOW()
);

-- ─── 2. USUARIOS (extends Supabase auth.users) ─────────────────
CREATE TABLE IF NOT EXISTS users (
  id                UUID PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
  nome              VARCHAR(255) NOT NULL,
  email             VARCHAR(255) NOT NULL UNIQUE,
  role              VARCHAR(20) DEFAULT 'transportadora'
                    CHECK (role IN ('admin', 'transportadora')),
  transportadora_id UUID REFERENCES transportadoras(id) ON DELETE SET NULL,
  avatar_url        TEXT,
  created_at        TIMESTAMPTZ DEFAULT NOW(),
  updated_at        TIMESTAMPTZ DEFAULT NOW()
);

-- ─── 3. OCORRENCIAS ────────────────────────────────────────────
CREATE TABLE IF NOT EXISTS ocorrencias (
  id                UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  numero            SERIAL UNIQUE,
  pedido_nf         VARCHAR(100) NOT NULL,
  tipo              VARCHAR(50)  NOT NULL
                    CHECK (tipo IN ('Atraso','Avaria','Extravio','Outros')),
  status            VARCHAR(50)  DEFAULT 'Aberto'
                    CHECK (status IN ('Aberto','Em análise','Resolvido')),
  descricao         TEXT NOT NULL,
  data_ocorrencia   DATE DEFAULT CURRENT_DATE,
  transportadora_id UUID NOT NULL REFERENCES transportadoras(id),
  criado_por        UUID NOT NULL REFERENCES users(id),
  resolvido_por     UUID REFERENCES users(id),
  resolvido_em      TIMESTAMPTZ,
  created_at        TIMESTAMPTZ DEFAULT NOW(),
  updated_at        TIMESTAMPTZ DEFAULT NOW()
);

-- ─── 4. COMENTARIOS ────────────────────────────────────────────
CREATE TABLE IF NOT EXISTS comentarios (
  id            UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  ocorrencia_id UUID NOT NULL REFERENCES ocorrencias(id) ON DELETE CASCADE,
  autor_id      UUID NOT NULL REFERENCES users(id),
  texto         TEXT NOT NULL,
  is_system     BOOLEAN DEFAULT false,
  created_at    TIMESTAMPTZ DEFAULT NOW()
);

-- ─── 5. ANEXOS ─────────────────────────────────────────────────
CREATE TABLE IF NOT EXISTS anexos (
  id            UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  ocorrencia_id UUID NOT NULL REFERENCES ocorrencias(id) ON DELETE CASCADE,
  nome_arquivo  VARCHAR(255) NOT NULL,
  storage_path  TEXT NOT NULL,
  url_publica   TEXT,
  tamanho       INTEGER,
  tipo_mime     VARCHAR(100),
  enviado_por   UUID REFERENCES users(id),
  created_at    TIMESTAMPTZ DEFAULT NOW()
);

-- ─── ÍNDICES ───────────────────────────────────────────────────
CREATE INDEX IF NOT EXISTS idx_ocorrencias_status
  ON ocorrencias(status);
CREATE INDEX IF NOT EXISTS idx_ocorrencias_transportadora
  ON ocorrencias(transportadora_id);
CREATE INDEX IF NOT EXISTS idx_ocorrencias_tipo
  ON ocorrencias(tipo);
CREATE INDEX IF NOT EXISTS idx_ocorrencias_data
  ON ocorrencias(data_ocorrencia DESC);
CREATE INDEX IF NOT EXISTS idx_ocorrencias_criado_por
  ON ocorrencias(criado_por);
CREATE INDEX IF NOT EXISTS idx_comentarios_ocorrencia
  ON comentarios(ocorrencia_id);
CREATE INDEX IF NOT EXISTS idx_users_transportadora
  ON users(transportadora_id);
CREATE INDEX IF NOT EXISTS idx_users_role
  ON users(role);

-- ─── TRIGGER updated_at ────────────────────────────────────────
CREATE OR REPLACE FUNCTION fn_update_updated_at()
RETURNS TRIGGER AS $$
BEGIN
  NEW.updated_at = NOW();
  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trg_ocorrencias_updated_at
  BEFORE UPDATE ON ocorrencias
  FOR EACH ROW EXECUTE FUNCTION fn_update_updated_at();

CREATE TRIGGER trg_users_updated_at
  BEFORE UPDATE ON users
  FOR EACH ROW EXECUTE FUNCTION fn_update_updated_at();

-- ─── ROW LEVEL SECURITY ────────────────────────────────────────
ALTER TABLE ocorrencias      ENABLE ROW LEVEL SECURITY;
ALTER TABLE comentarios      ENABLE ROW LEVEL SECURITY;
ALTER TABLE anexos           ENABLE ROW LEVEL SECURITY;
ALTER TABLE transportadoras  ENABLE ROW LEVEL SECURITY;
ALTER TABLE users            ENABLE ROW LEVEL SECURITY;

-- Helper function: get current user role
CREATE OR REPLACE FUNCTION current_user_role()
RETURNS TEXT AS $$
  SELECT role FROM users WHERE id = auth.uid()
$$ LANGUAGE sql SECURITY DEFINER;

-- Helper function: get current user's transportadora_id
CREATE OR REPLACE FUNCTION current_user_transportadora()
RETURNS UUID AS $$
  SELECT transportadora_id FROM users WHERE id = auth.uid()
$$ LANGUAGE sql SECURITY DEFINER;

-- OCORRENCIAS: admins veem tudo, transportadoras veem apenas as suas
CREATE POLICY "ocorrencias_select_admin" ON ocorrencias
  FOR SELECT USING (current_user_role() = 'admin');

CREATE POLICY "ocorrencias_select_transp" ON ocorrencias
  FOR SELECT USING (
    current_user_role() = 'transportadora' AND
    transportadora_id = current_user_transportadora()
  );

CREATE POLICY "ocorrencias_insert_transp" ON ocorrencias
  FOR INSERT WITH CHECK (
    transportadora_id = current_user_transportadora()
  );

CREATE POLICY "ocorrencias_update_admin" ON ocorrencias
  FOR UPDATE USING (current_user_role() = 'admin');

-- COMENTARIOS
CREATE POLICY "comentarios_select" ON comentarios
  FOR SELECT USING (
    current_user_role() = 'admin' OR
    ocorrencia_id IN (
      SELECT id FROM ocorrencias
      WHERE transportadora_id = current_user_transportadora()
    )
  );

CREATE POLICY "comentarios_insert" ON comentarios
  FOR INSERT WITH CHECK (autor_id = auth.uid());

-- ANEXOS: mesma lógica que comentários
CREATE POLICY "anexos_select" ON anexos
  FOR SELECT USING (
    current_user_role() = 'admin' OR
    ocorrencia_id IN (
      SELECT id FROM ocorrencias
      WHERE transportadora_id = current_user_transportadora()
    )
  );

CREATE POLICY "anexos_insert" ON anexos
  FOR INSERT WITH CHECK (enviado_por = auth.uid());

-- TRANSPORTADORAS: todos os autenticados leem, só admin escreve
CREATE POLICY "transportadoras_select" ON transportadoras
  FOR SELECT USING (auth.uid() IS NOT NULL);

CREATE POLICY "transportadoras_write_admin" ON transportadoras
  FOR ALL USING (current_user_role() = 'admin');

-- USERS: cada um vê a si mesmo, admins veem todos
CREATE POLICY "users_select_own" ON users
  FOR SELECT USING (id = auth.uid() OR current_user_role() = 'admin');

CREATE POLICY "users_update_own" ON users
  FOR UPDATE USING (id = auth.uid());

-- ─── STORAGE BUCKET para anexos ────────────────────────────────
-- Execute no painel do Supabase: Storage → New bucket → "logitrack-anexos" (private)
-- Ou via SQL:
-- INSERT INTO storage.buckets (id, name, public) VALUES ('logitrack-anexos', 'logitrack-anexos', false);

-- ─── SEED DATA (demo) ──────────────────────────────────────────
INSERT INTO transportadoras (nome, cnpj, email, telefone) VALUES
  ('Rápido Transportes Ltda.', '12.345.678/0001-99', 'contato@rapido.com.br', '(11) 3333-4444'),
  ('TransBrasil Logística', '98.765.432/0001-11', 'contato@transbrasil.com.br', '(11) 4444-5555'),
  ('Sul Express Cargas', '55.444.333/0001-22', 'contato@sulexpress.com.br', '(11) 5555-6666'),
  ('Norte Logística S.A.', '11.222.333/0001-44', 'contato@nortelogistica.com.br', '(11) 6666-7777')
ON CONFLICT DO NOTHING;

-- ══════════════════════════════════════════════════════════════
-- VIEWS ÚTEIS
-- ══════════════════════════════════════════════════════════════

-- View: dashboard KPIs por transportadora
CREATE OR REPLACE VIEW vw_kpis_transportadora AS
SELECT
  t.nome AS transportadora,
  COUNT(o.id) AS total,
  COUNT(o.id) FILTER (WHERE o.status = 'Aberto') AS abertos,
  COUNT(o.id) FILTER (WHERE o.status = 'Em análise') AS em_analise,
  COUNT(o.id) FILTER (WHERE o.status = 'Resolvido') AS resolvidos,
  AVG(EXTRACT(EPOCH FROM (o.resolvido_em - o.created_at))/3600)
    FILTER (WHERE o.status = 'Resolvido') AS tempo_medio_horas
FROM transportadoras t
LEFT JOIN ocorrencias o ON o.transportadora_id = t.id
GROUP BY t.id, t.nome;

-- View: ocorrências com nome da transportadora
CREATE OR REPLACE VIEW vw_ocorrencias_full AS
SELECT
  o.*,
  t.nome AS transportadora_nome,
  u.nome AS criador_nome,
  u.email AS criador_email
FROM ocorrencias o
JOIN transportadoras t ON t.id = o.transportadora_id
JOIN users u ON u.id = o.criado_por;
