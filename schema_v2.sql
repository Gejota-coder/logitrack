-- ══════════════════════════════════════════════════════════════════
-- LogiTrack v2 — Suzano S.A.
-- Schema completo: Pedidos + Tracking + Ocorrências
-- Execute no SQL Editor: https://app.supabase.com → SQL Editor
-- ══════════════════════════════════════════════════════════════════

-- ─── EXTENSÕES ─────────────────────────────────────────────────
CREATE EXTENSION IF NOT EXISTS "pgcrypto";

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

-- ─── 2. USUARIOS ───────────────────────────────────────────────
-- role: 'admin' | 'transportadora' | 'cliente'
CREATE TABLE IF NOT EXISTS users (
  id                UUID PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
  nome              VARCHAR(255) NOT NULL,
  email             VARCHAR(255) NOT NULL UNIQUE,
  role              VARCHAR(20)  DEFAULT 'cliente'
                    CHECK (role IN ('admin', 'transportadora', 'cliente')),
  transportadora_id UUID REFERENCES transportadoras(id) ON DELETE SET NULL,
  avatar_url        TEXT,
  created_at        TIMESTAMPTZ DEFAULT NOW(),
  updated_at        TIMESTAMPTZ DEFAULT NOW()
);

-- ─── 3. PEDIDOS ────────────────────────────────────────────────
CREATE TABLE IF NOT EXISTS pedidos (
  id                UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  codigo            VARCHAR(30) UNIQUE NOT NULL,   -- LT-2024-00142
  nf                VARCHAR(100),                  -- NF-45123
  destinatario      VARCHAR(255) NOT NULL,
  cliente_id        UUID REFERENCES users(id) ON DELETE SET NULL,
  transportadora_id UUID REFERENCES transportadoras(id) ON DELETE SET NULL,
  status            VARCHAR(50) DEFAULT 'Pedido criado'
                    CHECK (status IN (
                      'Pedido criado','Em preparação','Em transporte',
                      'Saiu para entrega','Entregue',
                      'Tentativa de entrega','Aguardando retirada','Cancelado'
                    )),
  endereco          TEXT,
  prazo_entrega     DATE,
  peso_kg           NUMERIC(10,2),
  observacoes       TEXT,
  criado_por        UUID REFERENCES users(id),
  resolvido_em      TIMESTAMPTZ,
  created_at        TIMESTAMPTZ DEFAULT NOW(),
  updated_at        TIMESTAMPTZ DEFAULT NOW()
);

-- Sequence para código automático
CREATE SEQUENCE IF NOT EXISTS pedido_seq START 142;

CREATE OR REPLACE FUNCTION generate_pedido_codigo()
RETURNS TRIGGER AS $$
BEGIN
  IF NEW.codigo IS NULL OR NEW.codigo = '' THEN
    NEW.codigo := 'LT-' || TO_CHAR(NOW(), 'YYYY') || '-' ||
                  LPAD(nextval('pedido_seq')::TEXT, 5, '0');
  END IF;
  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trg_pedido_codigo
  BEFORE INSERT ON pedidos
  FOR EACH ROW EXECUTE FUNCTION generate_pedido_codigo();

-- ─── 4. STATUS UPDATES (tracking) ──────────────────────────────
CREATE TABLE IF NOT EXISTS status_updates (
  id            UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  pedido_id     UUID NOT NULL REFERENCES pedidos(id) ON DELETE CASCADE,
  status        VARCHAR(50) NOT NULL,
  descricao     TEXT,
  localizacao   VARCHAR(255),
  criado_por    UUID REFERENCES users(id),
  is_system     BOOLEAN DEFAULT false,
  created_at    TIMESTAMPTZ DEFAULT NOW()
);

-- ─── 5. OCORRENCIAS ────────────────────────────────────────────
CREATE TABLE IF NOT EXISTS ocorrencias (
  id                UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  numero            SERIAL UNIQUE,
  pedido_id         UUID REFERENCES pedidos(id) ON DELETE SET NULL,
  pedido_nf         VARCHAR(100) NOT NULL,
  tipo              VARCHAR(50) NOT NULL
                    CHECK (tipo IN ('Atraso','Avaria','Extravio','Outros')),
  status            VARCHAR(50) DEFAULT 'Aberto'
                    CHECK (status IN ('Aberto','Em análise','Resolvido')),
  descricao         TEXT NOT NULL,
  data_ocorrencia   DATE DEFAULT CURRENT_DATE,
  transportadora_id UUID REFERENCES transportadoras(id),
  criado_por        UUID NOT NULL REFERENCES users(id),
  resolvido_por     UUID REFERENCES users(id),
  resolvido_em      TIMESTAMPTZ,
  created_at        TIMESTAMPTZ DEFAULT NOW(),
  updated_at        TIMESTAMPTZ DEFAULT NOW()
);

-- ─── 6. COMENTARIOS ────────────────────────────────────────────
CREATE TABLE IF NOT EXISTS comentarios (
  id            UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  ocorrencia_id UUID NOT NULL REFERENCES ocorrencias(id) ON DELETE CASCADE,
  autor_id      UUID NOT NULL REFERENCES users(id),
  texto         TEXT NOT NULL,
  is_system     BOOLEAN DEFAULT false,
  created_at    TIMESTAMPTZ DEFAULT NOW()
);

-- ─── 7. ANEXOS ─────────────────────────────────────────────────
CREATE TABLE IF NOT EXISTS anexos (
  id            UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  pedido_id     UUID REFERENCES pedidos(id) ON DELETE CASCADE,
  ocorrencia_id UUID REFERENCES ocorrencias(id) ON DELETE CASCADE,
  nome_arquivo  VARCHAR(255) NOT NULL,
  storage_path  TEXT NOT NULL,
  url_publica   TEXT,
  tamanho       INTEGER,
  tipo_mime     VARCHAR(100),
  enviado_por   UUID REFERENCES users(id),
  created_at    TIMESTAMPTZ DEFAULT NOW(),
  CONSTRAINT anexo_ref CHECK (
    (pedido_id IS NOT NULL) OR (ocorrencia_id IS NOT NULL)
  )
);

-- ─── ÍNDICES ───────────────────────────────────────────────────
CREATE INDEX IF NOT EXISTS idx_pedidos_status        ON pedidos(status);
CREATE INDEX IF NOT EXISTS idx_pedidos_transportadora ON pedidos(transportadora_id);
CREATE INDEX IF NOT EXISTS idx_pedidos_cliente        ON pedidos(cliente_id);
CREATE INDEX IF NOT EXISTS idx_pedidos_prazo          ON pedidos(prazo_entrega);
CREATE INDEX IF NOT EXISTS idx_pedidos_codigo         ON pedidos(codigo);
CREATE INDEX IF NOT EXISTS idx_status_updates_pedido  ON status_updates(pedido_id);
CREATE INDEX IF NOT EXISTS idx_status_updates_created ON status_updates(created_at DESC);
CREATE INDEX IF NOT EXISTS idx_ocorrencias_status     ON ocorrencias(status);
CREATE INDEX IF NOT EXISTS idx_ocorrencias_transp     ON ocorrencias(transportadora_id);
CREATE INDEX IF NOT EXISTS idx_ocorrencias_tipo       ON ocorrencias(tipo);
CREATE INDEX IF NOT EXISTS idx_ocorrencias_data       ON ocorrencias(data_ocorrencia DESC);
CREATE INDEX IF NOT EXISTS idx_comentarios_ocorrencia ON comentarios(ocorrencia_id);
CREATE INDEX IF NOT EXISTS idx_users_role             ON users(role);
CREATE INDEX IF NOT EXISTS idx_users_transportadora   ON users(transportadora_id);

-- ─── TRIGGER updated_at ────────────────────────────────────────
CREATE OR REPLACE FUNCTION fn_update_updated_at()
RETURNS TRIGGER AS $$
BEGIN NEW.updated_at = NOW(); RETURN NEW; END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trg_pedidos_updated_at
  BEFORE UPDATE ON pedidos
  FOR EACH ROW EXECUTE FUNCTION fn_update_updated_at();

CREATE TRIGGER trg_ocorrencias_updated_at
  BEFORE UPDATE ON ocorrencias
  FOR EACH ROW EXECUTE FUNCTION fn_update_updated_at();

CREATE TRIGGER trg_users_updated_at
  BEFORE UPDATE ON users
  FOR EACH ROW EXECUTE FUNCTION fn_update_updated_at();

-- ─── TRIGGER: auto-registrar evento ao mudar status ────────────
CREATE OR REPLACE FUNCTION fn_pedido_status_event()
RETURNS TRIGGER AS $$
BEGIN
  IF OLD.status IS DISTINCT FROM NEW.status THEN
    INSERT INTO status_updates (pedido_id, status, descricao, is_system)
    VALUES (NEW.id, NEW.status,
      'Status atualizado automaticamente de "' || COALESCE(OLD.status,'') || '" para "' || NEW.status || '"',
      true
    );
    IF NEW.status = 'Entregue' THEN
      NEW.resolvido_em = NOW();
    END IF;
  END IF;
  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trg_pedido_status_event
  BEFORE UPDATE ON pedidos
  FOR EACH ROW EXECUTE FUNCTION fn_pedido_status_event();

-- ─── TRIGGER: indicador de atraso automático ───────────────────
-- Atualiza status para "Atrasado" via job/cron ou via função
CREATE OR REPLACE FUNCTION fn_check_sla()
RETURNS TABLE(pedido_id UUID, codigo VARCHAR, dias_atraso INTEGER) AS $$
  SELECT p.id, p.codigo,
         EXTRACT(DAY FROM NOW() - p.prazo_entrega)::INTEGER AS dias_atraso
  FROM pedidos p
  WHERE p.status NOT IN ('Entregue','Cancelado')
    AND p.prazo_entrega < CURRENT_DATE;
$$ LANGUAGE sql;

-- ─── ROW LEVEL SECURITY ────────────────────────────────────────
ALTER TABLE pedidos        ENABLE ROW LEVEL SECURITY;
ALTER TABLE status_updates ENABLE ROW LEVEL SECURITY;
ALTER TABLE ocorrencias    ENABLE ROW LEVEL SECURITY;
ALTER TABLE comentarios    ENABLE ROW LEVEL SECURITY;
ALTER TABLE anexos         ENABLE ROW LEVEL SECURITY;
ALTER TABLE transportadoras ENABLE ROW LEVEL SECURITY;
ALTER TABLE users          ENABLE ROW LEVEL SECURITY;

-- ── Helper functions ──────────────────────────────────────────
CREATE OR REPLACE FUNCTION current_user_role()
RETURNS TEXT AS $$
  SELECT role FROM users WHERE id = auth.uid()
$$ LANGUAGE sql SECURITY DEFINER STABLE;

CREATE OR REPLACE FUNCTION current_user_transportadora()
RETURNS UUID AS $$
  SELECT transportadora_id FROM users WHERE id = auth.uid()
$$ LANGUAGE sql SECURITY DEFINER STABLE;

CREATE OR REPLACE FUNCTION current_user_is_cliente()
RETURNS BOOLEAN AS $$
  SELECT role = 'cliente' FROM users WHERE id = auth.uid()
$$ LANGUAGE sql SECURITY DEFINER STABLE;

-- ── PEDIDOS policies ──────────────────────────────────────────
-- Admin vê tudo
CREATE POLICY "pedidos_admin_all" ON pedidos
  FOR ALL USING (current_user_role() = 'admin');

-- Transportadora vê apenas os seus
CREATE POLICY "pedidos_transp_select" ON pedidos
  FOR SELECT USING (
    current_user_role() = 'transportadora' AND
    transportadora_id = current_user_transportadora()
  );

CREATE POLICY "pedidos_transp_update" ON pedidos
  FOR UPDATE USING (
    current_user_role() = 'transportadora' AND
    transportadora_id = current_user_transportadora()
  );

-- Cliente vê apenas os seus pedidos
CREATE POLICY "pedidos_cliente_select" ON pedidos
  FOR SELECT USING (
    current_user_role() = 'cliente' AND
    cliente_id = auth.uid()
  );

-- Tracking público: qualquer um pode consultar por código (via função)
-- (implementar via edge function ou RPC)

-- ── STATUS UPDATES policies ────────────────────────────────────
CREATE POLICY "status_updates_admin" ON status_updates
  FOR ALL USING (current_user_role() = 'admin');

CREATE POLICY "status_updates_transp_select" ON status_updates
  FOR SELECT USING (
    pedido_id IN (
      SELECT id FROM pedidos WHERE transportadora_id = current_user_transportadora()
    )
  );

CREATE POLICY "status_updates_transp_insert" ON status_updates
  FOR INSERT WITH CHECK (
    pedido_id IN (
      SELECT id FROM pedidos WHERE transportadora_id = current_user_transportadora()
    )
  );

CREATE POLICY "status_updates_cliente" ON status_updates
  FOR SELECT USING (
    pedido_id IN (SELECT id FROM pedidos WHERE cliente_id = auth.uid())
  );

-- ── OCORRENCIAS policies ───────────────────────────────────────
CREATE POLICY "ocorrencias_admin_all" ON ocorrencias
  FOR ALL USING (current_user_role() = 'admin');

CREATE POLICY "ocorrencias_transp_select" ON ocorrencias
  FOR SELECT USING (
    current_user_role() = 'transportadora' AND
    transportadora_id = current_user_transportadora()
  );

CREATE POLICY "ocorrencias_transp_insert" ON ocorrencias
  FOR INSERT WITH CHECK (
    transportadora_id = current_user_transportadora()
  );

-- ── COMENTARIOS ────────────────────────────────────────────────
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

-- ── TRANSPORTADORAS ────────────────────────────────────────────
CREATE POLICY "transportadoras_select" ON transportadoras
  FOR SELECT USING (auth.uid() IS NOT NULL);

CREATE POLICY "transportadoras_write_admin" ON transportadoras
  FOR ALL USING (current_user_role() = 'admin');

-- ── USERS ──────────────────────────────────────────────────────
CREATE POLICY "users_select_own" ON users
  FOR SELECT USING (id = auth.uid() OR current_user_role() = 'admin');

CREATE POLICY "users_update_own" ON users
  FOR UPDATE USING (id = auth.uid());

-- ── ANEXOS ─────────────────────────────────────────────────────
CREATE POLICY "anexos_select" ON anexos
  FOR SELECT USING (
    current_user_role() = 'admin' OR
    pedido_id IN (
      SELECT id FROM pedidos WHERE transportadora_id = current_user_transportadora()
        OR cliente_id = auth.uid()
    )
  );

CREATE POLICY "anexos_insert" ON anexos
  FOR INSERT WITH CHECK (enviado_por = auth.uid());

-- ══════════════════════════════════════════════════════════════
-- RPC: rastreio público (sem autenticação)
-- ══════════════════════════════════════════════════════════════
CREATE OR REPLACE FUNCTION public_track_pedido(p_codigo TEXT)
RETURNS JSON AS $$
DECLARE
  pedido_row pedidos%ROWTYPE;
  result JSON;
BEGIN
  SELECT * INTO pedido_row
  FROM pedidos
  WHERE codigo = p_codigo OR nf = p_codigo;

  IF NOT FOUND THEN
    RETURN json_build_object('error', 'Pedido não encontrado');
  END IF;

  SELECT json_build_object(
    'id',          pedido_row.id,
    'codigo',      pedido_row.codigo,
    'nf',          pedido_row.nf,
    'destinatario',pedido_row.destinatario,
    'status',      pedido_row.status,
    'prazo',       pedido_row.prazo_entrega,
    'transportadora', (SELECT nome FROM transportadoras WHERE id = pedido_row.transportadora_id),
    'eventos', (
      SELECT json_agg(json_build_object(
        'status',     su.status,
        'descricao',  su.descricao,
        'localizacao',su.localizacao,
        'created_at', su.created_at
      ) ORDER BY su.created_at)
      FROM status_updates su
      WHERE su.pedido_id = pedido_row.id
    )
  ) INTO result;

  RETURN result;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- Permitir acesso anônimo ao tracking
GRANT EXECUTE ON FUNCTION public_track_pedido(TEXT) TO anon;

-- ══════════════════════════════════════════════════════════════
-- VIEWS
-- ══════════════════════════════════════════════════════════════

-- View: pedidos completos com nomes
CREATE OR REPLACE VIEW vw_pedidos_full AS
SELECT
  p.*,
  t.nome  AS transportadora_nome,
  u.nome  AS cliente_nome,
  u.email AS cliente_email,
  (
    SELECT json_agg(json_build_object(
      'status',     su.status,
      'descricao',  su.descricao,
      'localizacao',su.localizacao,
      'created_at', su.created_at
    ) ORDER BY su.created_at)
    FROM status_updates su WHERE su.pedido_id = p.id
  ) AS historico,
  CASE
    WHEN p.status = 'Entregue' THEN 'ok'
    WHEN p.prazo_entrega < CURRENT_DATE THEN 'over'
    WHEN p.prazo_entrega <= CURRENT_DATE + 2 THEN 'warn'
    ELSE 'ok'
  END AS sla_status
FROM pedidos p
LEFT JOIN transportadoras t ON t.id = p.transportadora_id
LEFT JOIN users u ON u.id = p.cliente_id;

-- View: KPIs por transportadora
CREATE OR REPLACE VIEW vw_kpis_transportadora AS
SELECT
  t.nome AS transportadora,
  COUNT(p.id) AS total,
  COUNT(p.id) FILTER (WHERE p.status = 'Entregue') AS entregues,
  COUNT(p.id) FILTER (WHERE p.status NOT IN ('Entregue','Cancelado')) AS em_andamento,
  COUNT(p.id) FILTER (WHERE p.prazo_entrega < CURRENT_DATE AND p.status NOT IN ('Entregue','Cancelado')) AS atrasados,
  ROUND(
    COUNT(p.id) FILTER (WHERE p.status = 'Entregue' AND p.resolvido_em <= p.prazo_entrega::TIMESTAMPTZ)::NUMERIC /
    NULLIF(COUNT(p.id) FILTER (WHERE p.status = 'Entregue'), 0) * 100, 1
  ) AS sla_pct,
  AVG(EXTRACT(EPOCH FROM (p.resolvido_em - p.created_at))/86400)
    FILTER (WHERE p.status = 'Entregue') AS tme_dias
FROM transportadoras t
LEFT JOIN pedidos p ON p.transportadora_id = t.id
GROUP BY t.id, t.nome;

-- View: ocorrências completas
CREATE OR REPLACE VIEW vw_ocorrencias_full AS
SELECT
  o.*,
  t.nome AS transportadora_nome,
  u.nome AS criador_nome,
  u.email AS criador_email
FROM ocorrencias o
JOIN transportadoras t ON t.id = o.transportadora_id
JOIN users u ON u.id = o.criado_por;

-- View: dashboard geral
CREATE OR REPLACE VIEW vw_dashboard_geral AS
SELECT
  COUNT(*) AS total_pedidos,
  COUNT(*) FILTER (WHERE status = 'Entregue') AS entregues,
  COUNT(*) FILTER (WHERE status NOT IN ('Entregue','Cancelado')) AS em_andamento,
  COUNT(*) FILTER (WHERE prazo_entrega < CURRENT_DATE AND status NOT IN ('Entregue','Cancelado')) AS atrasados,
  AVG(EXTRACT(EPOCH FROM (resolvido_em - created_at))/86400)
    FILTER (WHERE status = 'Entregue') AS tme_dias
FROM pedidos;

-- ══════════════════════════════════════════════════════════════
-- STORAGE BUCKET
-- ══════════════════════════════════════════════════════════════
-- Execute no painel Supabase → Storage → New Bucket:
-- Nome: "logitrack-anexos" (private)
-- Ou via SQL:
INSERT INTO storage.buckets (id, name, public)
VALUES ('logitrack-anexos', 'logitrack-anexos', false)
ON CONFLICT DO NOTHING;

-- ══════════════════════════════════════════════════════════════
-- SEED DATA (demonstração)
-- ══════════════════════════════════════════════════════════════
INSERT INTO transportadoras (nome, cnpj, email, telefone) VALUES
  ('Rápido Transportes Ltda.', '12.345.678/0001-99', 'contato@rapido.com.br', '(11) 3333-4444'),
  ('TransBrasil Logística',    '98.765.432/0001-11', 'contato@transbrasil.com.br', '(11) 4444-5555'),
  ('Sul Express Cargas',       '55.444.333/0001-22', 'contato@sulexpress.com.br', '(11) 5555-6666'),
  ('Norte Logística S.A.',     '11.222.333/0001-44', 'contato@nortelogistica.com.br', '(11) 6666-7777')
ON CONFLICT DO NOTHING;

-- ══════════════════════════════════════════════════════════════
-- REALTIME (habilitar nas tabelas de tracking)
-- ══════════════════════════════════════════════════════════════
-- Execute no Supabase → Database → Replication:
-- Habilitar para: pedidos, status_updates, ocorrencias
-- Ou via SQL:
ALTER PUBLICATION supabase_realtime ADD TABLE pedidos;
ALTER PUBLICATION supabase_realtime ADD TABLE status_updates;
ALTER PUBLICATION supabase_realtime ADD TABLE ocorrencias;
