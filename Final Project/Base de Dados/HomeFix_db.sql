CREATE TABLE Utilizadores (
    utilizador_id   SERIAL PRIMARY KEY,
    nome            VARCHAR(100) NOT NULL,
    email           VARCHAR(150) NOT NULL UNIQUE,
    telefone        VARCHAR(20),
    password_hash   VARCHAR(255) NOT NULL,
    tipo_utilizador VARCHAR(20)  NOT NULL,
    estado          VARCHAR(20)  NOT NULL,
    data_registo    DATE DEFAULT CURRENT_DATE
);


CREATE TABLE Clientes (
    cliente_id      SERIAL PRIMARY KEY,
    utilizador_id   INTEGER NOT NULL UNIQUE,
    data_nascimento DATE,
    morada          VARCHAR(200),
    cidade          VARCHAR(100),

    FOREIGN KEY (utilizador_id) REFERENCES Utilizadores(utilizador_id)
);


CREATE TABLE Profissionais (
    profissional_id  SERIAL PRIMARY KEY,
    utilizador_id    INTEGER NOT NULL UNIQUE,
    nome_empresa     VARCHAR(150),
    nif              VARCHAR(20),
    descricao        TEXT,
    anos_experiencia INTEGER,
    especialidade    VARCHAR(100),
    cidade           VARCHAR(100),
    aprovado BOOLEAN DEFAULT FALSE,

    FOREIGN KEY (utilizador_id) REFERENCES Utilizadores(utilizador_id)
);



CREATE TABLE Categorias (
    categoria_id SERIAL PRIMARY KEY,
    nome         VARCHAR(100) NOT NULL,
    descricao    TEXT
);


CREATE TABLE Servicos (
    servico_id      SERIAL PRIMARY KEY,
    profissional_id INTEGER      NOT NULL,
    categoria_id    INTEGER      NOT NULL,
    nome            VARCHAR(150) NOT NULL,
    descricao       TEXT,
    preco           DECIMAL(10,2),
    tipo_preco      VARCHAR(20),

    FOREIGN KEY (profissional_id) REFERENCES Profissionais(profissional_id),
    FOREIGN KEY (categoria_id)    REFERENCES Categorias(categoria_id)
);


CREATE TABLE Pedidos (
    pedido_id    SERIAL PRIMARY KEY,
    cliente_id   INTEGER NOT NULL,
    categoria_id INTEGER NOT NULL,
    titulo       VARCHAR(150) NOT NULL,
    descricao    TEXT NOT NULL,
    morada       VARCHAR(200),
    cidade       VARCHAR(100),
    data_pedido  DATE DEFAULT CURRENT_DATE,
    estado       VARCHAR(30),

    FOREIGN KEY (cliente_id)   REFERENCES Clientes(cliente_id),
    FOREIGN KEY (categoria_id) REFERENCES Categorias(categoria_id)
);



CREATE TABLE Orcamentos (
    orcamento_id    SERIAL PRIMARY KEY,
    pedido_id       INTEGER NOT NULL,
    profissional_id INTEGER NOT NULL,
    descricao       TEXT,
    valor           DECIMAL(10,2) NOT NULL,
    data_orcamento  DATE DEFAULT CURRENT_DATE,
    estado          VARCHAR(30),

    FOREIGN KEY (pedido_id)       REFERENCES Pedidos(pedido_id),
    FOREIGN KEY (profissional_id) REFERENCES Profissionais(profissional_id)
);


CREATE TABLE Agendamentos (
    agendamento_id SERIAL PRIMARY KEY,
    pedido_id      INTEGER NOT NULL,
    orcamento_id   INTEGER NOT NULL,
    data_agendada  DATE NOT NULL,
    hora           VARCHAR(10),
    estado         VARCHAR(30),

    FOREIGN KEY (pedido_id)    REFERENCES Pedidos(pedido_id),
    FOREIGN KEY (orcamento_id) REFERENCES Orcamentos(orcamento_id)
);


CREATE TABLE Pagamentos (
    pagamento_id     SERIAL PRIMARY KEY,
    agendamento_id   INTEGER       NOT NULL,
    valor            DECIMAL(10,2) NOT NULL,
    metodo_pagamento VARCHAR(30),
    estado           VARCHAR(30),
    data_pagamento   DATE,

    FOREIGN KEY (agendamento_id) REFERENCES Agendamentos(agendamento_id)
);



CREATE TABLE Avaliacoes (
    avaliacao_id    SERIAL PRIMARY KEY,
    cliente_id      INTEGER NOT NULL,
    profissional_id INTEGER NOT NULL,
    classificacao   INTEGER NOT NULL,
    comentario      TEXT,
    data_avaliacao  DATE DEFAULT CURRENT_DATE,

    FOREIGN KEY (cliente_id)      REFERENCES Clientes(cliente_id),
    FOREIGN KEY (profissional_id) REFERENCES Profissionais(profissional_id)
);


CREATE TABLE Mensagens (
    mensagem_id     SERIAL PRIMARY KEY,
    remetente_id    INTEGER NOT NULL,
    destinatario_id INTEGER NOT NULL,
    mensagem        TEXT    NOT NULL,
    data_envio      DATE DEFAULT CURRENT_DATE,
    lida            BOOLEAN DEFAULT FALSE,

    FOREIGN KEY (remetente_id)    REFERENCES Utilizadores(utilizador_id),
    FOREIGN KEY (destinatario_id) REFERENCES Utilizadores(utilizador_id)
);



CREATE TABLE Notificacoes (
    notificacao_id SERIAL PRIMARY KEY,
    utilizador_id  INTEGER      NOT NULL,
    titulo         VARCHAR(150) NOT NULL,
    mensagem       TEXT         NOT NULL,
    data_criacao   DATE DEFAULT CURRENT_DATE,
    lida           BOOLEAN DEFAULT FALSE,

    FOREIGN KEY (utilizador_id) REFERENCES Utilizadores(utilizador_id)
);



CREATE TABLE Favoritos (
    favorito_id     SERIAL PRIMARY KEY,
    cliente_id      INTEGER NOT NULL,
    profissional_id INTEGER NOT NULL,

    FOREIGN KEY (cliente_id)      REFERENCES Clientes(cliente_id),
    FOREIGN KEY (profissional_id) REFERENCES Profissionais(profissional_id)
);



CREATE TABLE Historico (
    historico_id SERIAL PRIMARY KEY,
    utilizador_id INTEGER NOT NULL,
    atividade VARCHAR(200) NOT NULL,
    data_atividade DATE DEFAULT CURRENT_DATE,

    FOREIGN KEY (utilizador_id) REFERENCES Utilizadores(utilizador_id)
);

