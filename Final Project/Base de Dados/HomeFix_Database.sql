
CREATE EXTENSION IF NOT EXISTS pgcrypto;

BEGIN;

-- ------------------------------------------------------------
-- 1. TIPOS
-- ------------------------------------------------------------

CREATE TYPE user_role AS ENUM ('ADMIN', 'SUB_ADMIN', 'CLIENT', 'PROFESSIONAL');

CREATE TYPE account_status AS ENUM ('PENDING', 'ACTIVE', 'INACTIVE', 'SUSPENDED');

CREATE TYPE professional_status AS ENUM ('PENDING', 'APPROVED', 'REJECTED', 'SUSPENDED');

CREATE TYPE service_pricing_type AS ENUM ('FIXED', 'HOURLY', 'QUOTE');

CREATE TYPE request_status AS ENUM (
    'OPEN', 'QUOTED', 'ACCEPTED', 'IN_PROGRESS',
    'COMPLETED', 'CANCELLED', 'CLOSED'
);

CREATE TYPE quote_status AS ENUM ('PENDING', 'ACCEPTED', 'REJECTED', 'WITHDRAWN', 'EXPIRED');

CREATE TYPE appointment_status AS ENUM (
    'SCHEDULED', 'CONFIRMED', 'IN_PROGRESS',
    'COMPLETED', 'CANCELLED', 'NO_SHOW'
);

CREATE TYPE payment_status AS ENUM (
    'PENDING', 'PROCESSING', 'PAID', 'FAILED', 'REFUNDED', 'PARTIALLY_REFUNDED', 'CANCELLED'
);

CREATE TYPE payment_method AS ENUM ('CARD', 'MB_WAY', 'BANK_TRANSFER', 'CASH', 'OTHER');

CREATE TYPE notification_status AS ENUM ('UNREAD', 'READ', 'ARCHIVED');

-- ------------------------------------------------------------
-- 2. UTILIZADORES E PERFIS
-- ------------------------------------------------------------

CREATE TABLE users (
    user_id         BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    role            user_role NOT NULL,
    first_name      VARCHAR(80) NOT NULL,
    last_name       VARCHAR(100) NOT NULL,
    email           VARCHAR(255) NOT NULL UNIQUE,
    phone           VARCHAR(30) UNIQUE,
    password_hash   TEXT NOT NULL,
    profile_photo   TEXT,
    status          account_status NOT NULL DEFAULT 'PENDING',
    email_verified  BOOLEAN NOT NULL DEFAULT FALSE,
    phone_verified  BOOLEAN NOT NULL DEFAULT FALSE,
    created_at      TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at      TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    last_login_at   TIMESTAMPTZ,
    CONSTRAINT chk_users_email CHECK (POSITION('@' IN email) > 1)
);

CREATE TABLE admin_profiles (
    user_id         BIGINT PRIMARY KEY REFERENCES users(user_id) ON DELETE CASCADE,
    internal_notes  TEXT
);

CREATE TABLE sub_admin_profiles (
    user_id             BIGINT PRIMARY KEY REFERENCES users(user_id) ON DELETE CASCADE,
    created_by_admin_id BIGINT REFERENCES users(user_id) ON DELETE SET NULL,
    permissions         JSONB NOT NULL DEFAULT '{}'::JSONB,
    internal_notes      TEXT
);

CREATE TABLE client_profiles (
    user_id         BIGINT PRIMARY KEY REFERENCES users(user_id) ON DELETE CASCADE,
    birth_date      DATE,
    preferred_language VARCHAR(10) NOT NULL DEFAULT 'pt-PT'
);

CREATE TABLE professional_profiles (
    user_id             BIGINT PRIMARY KEY REFERENCES users(user_id) ON DELETE CASCADE,
    business_name       VARCHAR(160),
    tax_number          VARCHAR(30) UNIQUE,
    description         TEXT,
    years_experience    SMALLINT NOT NULL DEFAULT 0,
    approval_status     professional_status NOT NULL DEFAULT 'PENDING',
    approved_by         BIGINT REFERENCES users(user_id) ON DELETE SET NULL,
    approved_at         TIMESTAMPTZ,
    average_rating      NUMERIC(3,2) NOT NULL DEFAULT 0,
    total_reviews       INTEGER NOT NULL DEFAULT 0,
    CONSTRAINT chk_professional_experience CHECK (years_experience >= 0),
    CONSTRAINT chk_professional_rating CHECK (average_rating BETWEEN 0 AND 5),
    CONSTRAINT chk_professional_reviews CHECK (total_reviews >= 0)
);

-- ------------------------------------------------------------
-- 3. MORADAS E ÁREAS DE ATUAÇÃO
-- ------------------------------------------------------------

CREATE TABLE addresses (
    address_id      BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    user_id         BIGINT NOT NULL REFERENCES users(user_id) ON DELETE CASCADE,
    label           VARCHAR(60) NOT NULL DEFAULT 'Principal',
    address_line    VARCHAR(200) NOT NULL,
    postal_code     VARCHAR(20) NOT NULL,
    city            VARCHAR(100) NOT NULL,
    district        VARCHAR(100),
    country         VARCHAR(80) NOT NULL DEFAULT 'Portugal',
    latitude        NUMERIC(9,6),
    longitude       NUMERIC(9,6),
    is_default      BOOLEAN NOT NULL DEFAULT FALSE,
    created_at      TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    CONSTRAINT chk_address_latitude CHECK (latitude IS NULL OR latitude BETWEEN -90 AND 90),
    CONSTRAINT chk_address_longitude CHECK (longitude IS NULL OR longitude BETWEEN -180 AND 180)
);

CREATE UNIQUE INDEX uq_addresses_default_per_user
    ON addresses(user_id) WHERE is_default = TRUE;

CREATE TABLE professional_areas (
    professional_user_id BIGINT NOT NULL REFERENCES professional_profiles(user_id) ON DELETE CASCADE,
    city                  VARCHAR(100) NOT NULL,
    district              VARCHAR(100),
    max_distance_km       NUMERIC(6,2),
    PRIMARY KEY (professional_user_id, city, district),
    CONSTRAINT chk_professional_area_distance CHECK (max_distance_km IS NULL OR max_distance_km >= 0)
);

-- ------------------------------------------------------------
-- 4. CATEGORIAS E SERVIÇOS
-- ------------------------------------------------------------

CREATE TABLE service_categories (
    category_id     BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    name            VARCHAR(100) NOT NULL UNIQUE,
    description     TEXT,
    is_active       BOOLEAN NOT NULL DEFAULT TRUE,
    created_at      TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE services (
    service_id          BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    professional_user_id BIGINT NOT NULL REFERENCES professional_profiles(user_id) ON DELETE CASCADE,
    category_id         BIGINT NOT NULL REFERENCES service_categories(category_id) ON DELETE RESTRICT,
    title               VARCHAR(150) NOT NULL,
    description         TEXT,
    pricing_type        service_pricing_type NOT NULL DEFAULT 'QUOTE',
    base_price          NUMERIC(10,2),
    estimated_duration_minutes INTEGER,
    is_active           BOOLEAN NOT NULL DEFAULT TRUE,
    created_at          TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at          TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    CONSTRAINT chk_service_price CHECK (base_price IS NULL OR base_price >= 0),
    CONSTRAINT chk_service_duration CHECK (estimated_duration_minutes IS NULL OR estimated_duration_minutes > 0),
    CONSTRAINT chk_service_pricing CHECK (
        (pricing_type = 'QUOTE') OR (base_price IS NOT NULL)
    )
);

-- ------------------------------------------------------------
-- 5. PEDIDOS, FOTOGRAFIAS E ORÇAMENTOS
-- ------------------------------------------------------------

CREATE TABLE service_requests (
    request_id          BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    client_user_id      BIGINT NOT NULL REFERENCES client_profiles(user_id) ON DELETE RESTRICT,
    category_id         BIGINT NOT NULL REFERENCES service_categories(category_id) ON DELETE RESTRICT,
    address_id          BIGINT REFERENCES addresses(address_id) ON DELETE SET NULL,
    title               VARCHAR(160) NOT NULL,
    description         TEXT NOT NULL,
    preferred_date      DATE,
    budget_min          NUMERIC(10,2),
    budget_max          NUMERIC(10,2),
    status              request_status NOT NULL DEFAULT 'OPEN',
    created_at          TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at          TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    completed_at        TIMESTAMPTZ,
    CONSTRAINT chk_request_budget CHECK (
        (budget_min IS NULL OR budget_min >= 0) AND
        (budget_max IS NULL OR budget_max >= 0) AND
        (budget_min IS NULL OR budget_max IS NULL OR budget_max >= budget_min)
    )
);

CREATE TABLE request_attachments (
    attachment_id   BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    request_id      BIGINT NOT NULL REFERENCES service_requests(request_id) ON DELETE CASCADE,
    file_url        TEXT NOT NULL,
    file_name       VARCHAR(255),
    uploaded_at     TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE quotes (
    quote_id                BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    request_id              BIGINT NOT NULL REFERENCES service_requests(request_id) ON DELETE CASCADE,
    professional_user_id    BIGINT NOT NULL REFERENCES professional_profiles(user_id) ON DELETE RESTRICT,
    description             TEXT NOT NULL,
    amount                  NUMERIC(10,2) NOT NULL,
    estimated_duration_days SMALLINT,
    valid_until             TIMESTAMPTZ,
    status                  quote_status NOT NULL DEFAULT 'PENDING',
    created_at              TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at              TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    CONSTRAINT chk_quote_amount CHECK (amount >= 0),
    CONSTRAINT chk_quote_duration CHECK (estimated_duration_days IS NULL OR estimated_duration_days > 0),
    CONSTRAINT uq_quote_professional_request UNIQUE (request_id, professional_user_id)
);

-- ------------------------------------------------------------
-- 6. AGENDAMENTOS, PAGAMENTOS E COMISSÕES
-- ------------------------------------------------------------

CREATE TABLE appointments (
    appointment_id     BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    request_id         BIGINT NOT NULL REFERENCES service_requests(request_id) ON DELETE RESTRICT,
    quote_id           BIGINT NOT NULL UNIQUE REFERENCES quotes(quote_id) ON DELETE RESTRICT,
    client_user_id     BIGINT NOT NULL REFERENCES client_profiles(user_id) ON DELETE RESTRICT,
    professional_user_id BIGINT NOT NULL REFERENCES professional_profiles(user_id) ON DELETE RESTRICT,
    scheduled_start    TIMESTAMPTZ NOT NULL,
    scheduled_end      TIMESTAMPTZ,
    status             appointment_status NOT NULL DEFAULT 'SCHEDULED',
    completion_notes   TEXT,
    created_at         TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at         TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    CONSTRAINT chk_appointment_dates CHECK (scheduled_end IS NULL OR scheduled_end > scheduled_start)
);

CREATE TABLE payments (
    payment_id          BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    appointment_id      BIGINT NOT NULL REFERENCES appointments(appointment_id) ON DELETE RESTRICT,
    payer_user_id       BIGINT NOT NULL REFERENCES users(user_id) ON DELETE RESTRICT,
    amount              NUMERIC(10,2) NOT NULL,
    currency            CHAR(3) NOT NULL DEFAULT 'EUR',
    method              payment_method NOT NULL,
    status              payment_status NOT NULL DEFAULT 'PENDING',
    provider_name       VARCHAR(80),
    provider_reference  VARCHAR(180) UNIQUE,
    paid_at             TIMESTAMPTZ,
    created_at          TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    CONSTRAINT chk_payment_amount CHECK (amount > 0),
    CONSTRAINT chk_payment_currency CHECK (currency = 'EUR')
);

CREATE TABLE commissions (
    commission_id       BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    payment_id          BIGINT NOT NULL UNIQUE REFERENCES payments(payment_id) ON DELETE RESTRICT,
    gross_amount        NUMERIC(10,2) NOT NULL,
    commission_rate     NUMERIC(5,2) NOT NULL,
    commission_amount   NUMERIC(10,2) NOT NULL,
    professional_amount NUMERIC(10,2) NOT NULL,
    created_at          TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    CONSTRAINT chk_commission_gross CHECK (gross_amount >= 0),
    CONSTRAINT chk_commission_rate CHECK (commission_rate BETWEEN 0 AND 100),
    CONSTRAINT chk_commission_amount CHECK (commission_amount >= 0),
    CONSTRAINT chk_professional_amount CHECK (professional_amount >= 0),
    CONSTRAINT chk_commission_split CHECK (
        ROUND(commission_amount + professional_amount, 2) = ROUND(gross_amount, 2)
    )
);

-- ------------------------------------------------------------
-- 7. AVALIAÇÕES
-- ------------------------------------------------------------

CREATE TABLE reviews (
    review_id           BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    appointment_id      BIGINT NOT NULL UNIQUE REFERENCES appointments(appointment_id) ON DELETE RESTRICT,
    client_user_id      BIGINT NOT NULL REFERENCES client_profiles(user_id) ON DELETE RESTRICT,
    professional_user_id BIGINT NOT NULL REFERENCES professional_profiles(user_id) ON DELETE RESTRICT,
    rating              SMALLINT NOT NULL,
    comment             TEXT,
    created_at          TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    CONSTRAINT chk_review_rating CHECK (rating BETWEEN 1 AND 5)
);

-- ------------------------------------------------------------
-- 8. MENSAGENS E CONVERSAS
-- ------------------------------------------------------------

CREATE TABLE conversations (
    conversation_id     BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    request_id          BIGINT REFERENCES service_requests(request_id) ON DELETE SET NULL,
    client_user_id      BIGINT NOT NULL REFERENCES client_profiles(user_id) ON DELETE CASCADE,
    professional_user_id BIGINT NOT NULL REFERENCES professional_profiles(user_id) ON DELETE CASCADE,
    created_at          TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    CONSTRAINT uq_conversation_participants_request
        UNIQUE (request_id, client_user_id, professional_user_id)
);

CREATE TABLE messages (
    message_id          BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    conversation_id     BIGINT NOT NULL REFERENCES conversations(conversation_id) ON DELETE CASCADE,
    sender_user_id      BIGINT NOT NULL REFERENCES users(user_id) ON DELETE RESTRICT,
    message_text        TEXT NOT NULL,
    attachment_url      TEXT,
    sent_at             TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    read_at             TIMESTAMPTZ,
    CONSTRAINT chk_message_content CHECK (LENGTH(TRIM(message_text)) > 0 OR attachment_url IS NOT NULL)
);

-- ------------------------------------------------------------
-- 9. NOTIFICAÇÕES, FAVORITOS E HISTÓRICO
-- ------------------------------------------------------------

CREATE TABLE notifications (
    notification_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    user_id         BIGINT NOT NULL REFERENCES users(user_id) ON DELETE CASCADE,
    title           VARCHAR(150) NOT NULL,
    message         TEXT NOT NULL,
    status          notification_status NOT NULL DEFAULT 'UNREAD',
    target_url      TEXT,
    created_at      TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    read_at         TIMESTAMPTZ
);

CREATE TABLE favorites (
    client_user_id       BIGINT NOT NULL REFERENCES client_profiles(user_id) ON DELETE CASCADE,
    professional_user_id BIGINT NOT NULL REFERENCES professional_profiles(user_id) ON DELETE CASCADE,
    created_at           TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    PRIMARY KEY (client_user_id, professional_user_id),
    CONSTRAINT chk_favorite_not_self CHECK (client_user_id <> professional_user_id)
);

CREATE TABLE activity_logs (
    activity_id     BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    user_id         BIGINT REFERENCES users(user_id) ON DELETE SET NULL,
    action          VARCHAR(100) NOT NULL,
    entity_type     VARCHAR(80),
    entity_id       BIGINT,
    details         JSONB NOT NULL DEFAULT '{}'::JSONB,
    ip_address      INET,
    created_at      TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- ------------------------------------------------------------
-- 10. ÍNDICES
-- ------------------------------------------------------------

CREATE INDEX idx_users_role_status ON users(role, status);
CREATE INDEX idx_addresses_user ON addresses(user_id);
CREATE INDEX idx_services_professional ON services(professional_user_id);
CREATE INDEX idx_services_category ON services(category_id);
CREATE INDEX idx_requests_client_status ON service_requests(client_user_id, status);
CREATE INDEX idx_requests_category_status ON service_requests(category_id, status);
CREATE INDEX idx_quotes_request_status ON quotes(request_id, status);
CREATE INDEX idx_quotes_professional ON quotes(professional_user_id);
CREATE INDEX idx_appointments_professional_date ON appointments(professional_user_id, scheduled_start);
CREATE INDEX idx_payments_status_created ON payments(status, created_at);
CREATE INDEX idx_messages_conversation_date ON messages(conversation_id, sent_at);
CREATE INDEX idx_notifications_user_status ON notifications(user_id, status);
CREATE INDEX idx_activity_logs_user_date ON activity_logs(user_id, created_at);

-- ------------------------------------------------------------
-- 11. TRIGGER updated_at
-- ------------------------------------------------------------

CREATE OR REPLACE FUNCTION set_updated_at()
RETURNS TRIGGER AS $$
BEGIN
    NEW.updated_at = NOW();
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trg_users_updated_at
BEFORE UPDATE ON users
FOR EACH ROW EXECUTE FUNCTION set_updated_at();

CREATE TRIGGER trg_services_updated_at
BEFORE UPDATE ON services
FOR EACH ROW EXECUTE FUNCTION set_updated_at();

CREATE TRIGGER trg_requests_updated_at
BEFORE UPDATE ON service_requests
FOR EACH ROW EXECUTE FUNCTION set_updated_at();

CREATE TRIGGER trg_quotes_updated_at
BEFORE UPDATE ON quotes
FOR EACH ROW EXECUTE FUNCTION set_updated_at();

CREATE TRIGGER trg_appointments_updated_at
BEFORE UPDATE ON appointments
FOR EACH ROW EXECUTE FUNCTION set_updated_at();

-- ------------------------------------------------------------
-- 12. DADOS DE DEMONSTRAÇÃO
-- Todos os utilizadores usam a password: HomeFixDemo!2026
-- A função crypt gera hashes bcrypt; nunca guardar passwords
-- em texto simples na aplicação.
-- ------------------------------------------------------------

INSERT INTO users (role, first_name, last_name, email, phone, password_hash, status, email_verified, phone_verified)
VALUES
('ADMIN', 'Ana', 'Martins', 'admin@homefix.pt', '+351910000001', crypt('HomeFixDemo!2026', gen_salt('bf')), 'ACTIVE', TRUE, TRUE),
('SUB_ADMIN', 'Pedro', 'Costa', 'pedro.costa@homefix.pt', '+351910000002', crypt('HomeFixDemo!2026', gen_salt('bf')), 'ACTIVE', TRUE, TRUE),
('CLIENT', 'Joana', 'Silva', 'joana.silva@email.pt', '+351910000003', crypt('HomeFixDemo!2026', gen_salt('bf')), 'ACTIVE', TRUE, TRUE),
('CLIENT', 'Miguel', 'Ferreira', 'miguel.ferreira@email.pt', '+351910000004', crypt('HomeFixDemo!2026', gen_salt('bf')), 'ACTIVE', TRUE, TRUE),
('PROFESSIONAL', 'Rui', 'Almeida', 'rui.almeida@homefix.pt', '+351910000005', crypt('HomeFixDemo!2026', gen_salt('bf')), 'ACTIVE', TRUE, TRUE),
('PROFESSIONAL', 'Carla', 'Sousa', 'carla.sousa@homefix.pt', '+351910000006', crypt('HomeFixDemo!2026', gen_salt('bf')), 'ACTIVE', TRUE, TRUE),
('PROFESSIONAL', 'Tiago', 'Pereira', 'tiago.pereira@homefix.pt', '+351910000007', crypt('HomeFixDemo!2026', gen_salt('bf')), 'PENDING', TRUE, FALSE);

-- Perfis administrativos
INSERT INTO admin_profiles (user_id)
SELECT user_id FROM users WHERE email = 'admin@homefix.pt';

INSERT INTO sub_admin_profiles (user_id, created_by_admin_id, permissions)
SELECT sub.user_id, adm.user_id,
       '{"manage_requests": true, "manage_professionals": true, "manage_users": false, "manage_finances": false}'::JSONB
FROM users sub
CROSS JOIN users adm
WHERE sub.email = 'pedro.costa@homefix.pt'
  AND adm.email = 'admin@homefix.pt';

-- Perfis de clientes
INSERT INTO client_profiles (user_id, birth_date)
SELECT user_id, DATE '1995-04-12' FROM users WHERE email = 'joana.silva@email.pt';

INSERT INTO client_profiles (user_id, birth_date)
SELECT user_id, DATE '1989-09-23' FROM users WHERE email = 'miguel.ferreira@email.pt';

-- Perfis profissionais
INSERT INTO professional_profiles
    (user_id, business_name, tax_number, description, years_experience, approval_status, approved_by, approved_at, average_rating, total_reviews)
SELECT u.user_id, 'Rui Canalizações', 'PT501234567',
       'Serviços de canalização, reparações e manutenção doméstica.', 8,
       'APPROVED', a.user_id, NOW() - INTERVAL '30 days', 4.80, 1
FROM users u CROSS JOIN users a
WHERE u.email = 'rui.almeida@homefix.pt' AND a.email = 'admin@homefix.pt';

INSERT INTO professional_profiles
    (user_id, business_name, tax_number, description, years_experience, approval_status, approved_by, approved_at, average_rating, total_reviews)
SELECT u.user_id, 'Carla Eletricidade', 'PT509876543',
       'Instalações elétricas, iluminação e resolução de avarias.', 6,
       'APPROVED', a.user_id, NOW() - INTERVAL '20 days', 5.00, 1
FROM users u CROSS JOIN users a
WHERE u.email = 'carla.sousa@homefix.pt' AND a.email = 'admin@homefix.pt';

INSERT INTO professional_profiles
    (user_id, business_name, tax_number, description, years_experience, approval_status)
SELECT user_id, 'Tiago Reparações', 'PT507654321',
       'Pequenas reparações e montagem de mobiliário.', 3, 'PENDING'
FROM users WHERE email = 'tiago.pereira@homefix.pt';

-- Moradas de demonstração
INSERT INTO addresses (user_id, label, address_line, postal_code, city, district, is_default)
SELECT user_id, 'Casa', 'Rua das Flores, 15', '3700-120', 'São João da Madeira', 'Aveiro', TRUE
FROM users WHERE email = 'joana.silva@email.pt';

INSERT INTO addresses (user_id, label, address_line, postal_code, city, district, is_default)
SELECT user_id, 'Casa', 'Avenida da Liberdade, 42', '3700-200', 'São João da Madeira', 'Aveiro', TRUE
FROM users WHERE email = 'miguel.ferreira@email.pt';

INSERT INTO addresses (user_id, label, address_line, postal_code, city, district, is_default)
SELECT user_id, 'Área profissional', 'Rua do Comércio, 8', '3700-100', 'São João da Madeira', 'Aveiro', TRUE
FROM users WHERE email = 'rui.almeida@homefix.pt';

INSERT INTO addresses (user_id, label, address_line, postal_code, city, district, is_default)
SELECT user_id, 'Área profissional', 'Rua da Indústria, 21', '3700-150', 'São João da Madeira', 'Aveiro', TRUE
FROM users WHERE email = 'carla.sousa@homefix.pt';

-- Áreas de atuação
INSERT INTO professional_areas (professional_user_id, city, district, max_distance_km)
SELECT user_id, 'São João da Madeira', 'Aveiro', 25
FROM users WHERE email IN ('rui.almeida@homefix.pt', 'carla.sousa@homefix.pt');

-- Categorias
INSERT INTO service_categories (name, description) VALUES
('Canalização', 'Instalação e reparação de sistemas de água e saneamento.'),
('Eletricidade', 'Instalações, manutenção e reparação elétrica.'),
('Pintura', 'Pintura interior e exterior de habitações.'),
('Montagem de móveis', 'Montagem e desmontagem de mobiliário.'),
('Pequenas reparações', 'Reparações e manutenção geral da casa.'),
('Limpeza', 'Serviços de limpeza doméstica.');

-- Serviços dos profissionais
INSERT INTO services (professional_user_id, category_id, title, description, pricing_type, base_price, estimated_duration_minutes)
SELECT u.user_id, c.category_id, 'Reparação de torneiras', 'Diagnóstico e reparação de torneiras com fugas.', 'FIXED', 35.00, 60
FROM users u CROSS JOIN service_categories c
WHERE u.email = 'rui.almeida@homefix.pt' AND c.name = 'Canalização';

INSERT INTO services (professional_user_id, category_id, title, description, pricing_type, base_price, estimated_duration_minutes)
SELECT u.user_id, c.category_id, 'Instalação de candeeiros', 'Instalação e substituição de candeeiros e luminárias.', 'HOURLY', 25.00, 60
FROM users u CROSS JOIN service_categories c
WHERE u.email = 'carla.sousa@homefix.pt' AND c.name = 'Eletricidade';

-- Pedidos
INSERT INTO service_requests
    (client_user_id, category_id, address_id, title, description, preferred_date, budget_min, budget_max, status)
SELECT u.user_id, c.category_id, a.address_id,
       'Torneira com fuga na cozinha',
       'A torneira da cozinha está a pingar continuamente. Pretendo diagnóstico e reparação.',
       CURRENT_DATE + 5, 25.00, 80.00, 'QUOTED'
FROM users u
CROSS JOIN service_categories c
JOIN addresses a ON a.user_id = u.user_id AND a.is_default = TRUE
WHERE u.email = 'joana.silva@email.pt' AND c.name = 'Canalização';

INSERT INTO service_requests
    (client_user_id, category_id, address_id, title, description, preferred_date, budget_min, budget_max, status)
SELECT u.user_id, c.category_id, a.address_id,
       'Instalação de iluminação na sala',
       'Pretendo substituir dois pontos de luz e instalar dois candeeiros.',
       CURRENT_DATE + 10, 40.00, 120.00, 'OPEN'
FROM users u
CROSS JOIN service_categories c
JOIN addresses a ON a.user_id = u.user_id AND a.is_default = TRUE
WHERE u.email = 'miguel.ferreira@email.pt' AND c.name = 'Eletricidade';

-- Orçamento para o primeiro pedido
INSERT INTO quotes (request_id, professional_user_id, description, amount, estimated_duration_days, valid_until, status)
SELECT r.request_id, p.user_id,
       'Deslocação, diagnóstico e reparação da torneira. Peças especiais serão orçamentadas à parte.',
       55.00, 1, NOW() + INTERVAL '7 days', 'PENDING'
FROM service_requests r
JOIN users c ON c.user_id = r.client_user_id
JOIN users p ON p.email = 'rui.almeida@homefix.pt'
WHERE c.email = 'joana.silva@email.pt';

-- Conversa e mensagens de demonstração
INSERT INTO conversations (request_id, client_user_id, professional_user_id)
SELECT r.request_id, r.client_user_id, p.user_id
FROM service_requests r
JOIN users c ON c.user_id = r.client_user_id
JOIN users p ON p.email = 'rui.almeida@homefix.pt'
WHERE c.email = 'joana.silva@email.pt';

INSERT INTO messages (conversation_id, sender_user_id, message_text)
SELECT cv.conversation_id, c.user_id, 'Bom dia! Consegue indicar se a reparação pode ser feita esta semana?'
FROM conversations cv
JOIN users c ON c.email = 'joana.silva@email.pt';

INSERT INTO messages (conversation_id, sender_user_id, message_text)
SELECT cv.conversation_id, p.user_id, 'Bom dia! Tenho disponibilidade na próxima quinta-feira. O orçamento já está disponível.'
FROM conversations cv
JOIN users p ON p.email = 'rui.almeida@homefix.pt';

-- Favorito
INSERT INTO favorites (client_user_id, professional_user_id)
SELECT c.user_id, p.user_id
FROM users c CROSS JOIN users p
WHERE c.email = 'joana.silva@email.pt'
  AND p.email = 'rui.almeida@homefix.pt';

-- Notificações
INSERT INTO notifications (user_id, title, message, target_url)
SELECT user_id, 'Bem-vindo ao HomeFix', 'A tua conta foi criada com sucesso.', '/perfil'
FROM users
WHERE email IN ('joana.silva@email.pt', 'miguel.ferreira@email.pt');

INSERT INTO notifications (user_id, title, message, target_url)
SELECT user_id, 'Novo pedido na tua área', 'Existe um novo pedido de eletricidade na tua área de atuação.', '/pedidos'
FROM users WHERE email = 'carla.sousa@homefix.pt';

-- Histórico de atividades
INSERT INTO activity_logs (user_id, action, entity_type, details)
SELECT user_id, 'ACCOUNT_CREATED', 'USER', '{"source":"demo_seed"}'::JSONB
FROM users;

INSERT INTO activity_logs (user_id, action, entity_type, details)
SELECT user_id, 'PROFESSIONAL_APPROVED', 'PROFESSIONAL_PROFILE',
       '{"approved_by":"admin@homefix.pt"}'::JSONB
FROM users WHERE email IN ('rui.almeida@homefix.pt', 'carla.sousa@homefix.pt');

COMMIT;

-- ------------------------------------------------------------
-- 13. CONSULTAS DE TESTE
-- Executar depois de criar os dados.
-- ------------------------------------------------------------

-- Listar utilizadores e respetivos perfis/estados:
-- SELECT user_id, first_name, last_name, email, role, status
-- FROM users ORDER BY user_id;

-- Listar profissionais aprovados:
-- SELECT u.first_name, u.last_name, pp.business_name, pp.average_rating
-- FROM users u
-- JOIN professional_profiles pp ON pp.user_id = u.user_id
-- WHERE pp.approval_status = 'APPROVED';

-- Consultar pedidos e respetivos clientes/categorias:
-- SELECT r.request_id, r.title, r.status, u.first_name, u.last_name, c.name AS category
-- FROM service_requests r
-- JOIN users u ON u.user_id = r.client_user_id
-- JOIN service_categories c ON c.category_id = r.category_id;

-- Consultar orçamentos:
-- SELECT q.quote_id, r.title, p.business_name, q.amount, q.status
-- FROM quotes q
-- JOIN service_requests r ON r.request_id = q.request_id
-- JOIN professional_profiles p ON p.user_id = q.professional_user_id;

-- NOTA DE DESENVOLVIMENTO:
-- As permissões e validações de acesso devem também ser aplicadas
-- no backend/API. Não confiar apenas no valor role enviado pelo cliente.
-- Antes de produção, definir políticas de retenção, RGPD, auditoria,
-- validação de NIF e integração segura com um prestador de pagamentos.
