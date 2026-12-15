INSERT INTO Utilizadores
    (nome, email, telefone, password_hash, tipo_utilizador, estado)
VALUES
    ('Ana Martins', 'admin@homefix.pt', '910000001', 'HASH_DEMO_ADMIN', 'ADMIN', 'ATIVO'),
    ('Pedro Costa', 'pedro@homefix.pt', '910000002', 'HASH_DEMO_SUBADMIN', 'SUB_ADMIN', 'ATIVO'),
    ('Joana Silva', 'joana@email.pt', '910000003', 'HASH_DEMO_CLIENTE1', 'CLIENTE', 'ATIVO'),
    ('Miguel Ferreira', 'miguel@email.pt', '910000004', 'HASH_DEMO_CLIENTE2', 'CLIENTE', 'ATIVO'),
    ('Rui Almeida', 'rui@homefix.pt', '910000005', 'HASH_DEMO_PRO1', 'PROFISSIONAL', 'ATIVO'),
    ('Carla Sousa', 'carla@homefix.pt', '910000006', 'HASH_DEMO_PRO2', 'PROFISSIONAL', 'ATIVO'),
    ('Tiago Pereira', 'tiago@homefix.pt', '910000007', 'HASH_DEMO_PRO3', 'PROFISSIONAL', 'PENDENTE');


INSERT INTO Clientes (utilizador_id, data_nascimento, morada, cidade)
VALUES
    (3, '1995-04-12', 'Rua das Flores, 15', 'Sao Joao da Madeira'),
    (4, '1989-09-23', 'Avenida da Liberdade, 42', 'Santa Maria da Feira');


INSERT INTO Profissionais
    (utilizador_id, nome_empresa, nif, descricao, anos_experiencia, especialidade, cidade, aprovado)
VALUES
    (5, 'Rui Canalizacoes', '501234567', 'Reparacao e manutencao de canalizacao.', 8, 'Canalizacao', 'Sao Joao da Madeira', TRUE),
    (6, 'Carla Eletricidade', '509876543', 'Instalacoes e reparacoes eletricas.', 6, 'Eletricidade', 'Sao Joao da Madeira', TRUE),
    (7, 'Tiago Reparacoes', '507654321', 'Pequenas reparacoes e montagem de moveis.', 3, 'Reparacoes', 'Oliveira de Azemeis', FALSE);


INSERT INTO Categorias (nome, descricao)
VALUES
    ('Canalizacao', 'Reparacao e instalacao de canalizacoes.'),
    ('Eletricidade', 'Instalacoes e reparacoes eletricas.'),
    ('Pintura', 'Pintura de interiores e exteriores.'),
    ('Montagem de moveis', 'Montagem e desmontagem de mobiliario.'),
    ('Pequenas reparacoes', 'Pequenas reparacoes domesticas.');


INSERT INTO Servicos
    (profissional_id, categoria_id, nome, descricao, preco, tipo_preco)
VALUES
    (1, 1, 'Reparacao de torneiras', 'Reparacao de torneiras com fugas.', 35.00, 'FIXO'),
    (2, 2, 'Instalacao de candeeiros', 'Instalacao de candeeiros e luminarias.', 25.00, 'POR HORA'),
    (3, 5, 'Montagem de mobiliario', 'Montagem de moveis domesticos.', 30.00, 'POR HORA');


INSERT INTO Pedidos
    (cliente_id, categoria_id, titulo, descricao, morada, cidade, estado)
VALUES
    (1, 1, 'Torneira com fuga', 'A torneira da cozinha esta sempre a pingar.', 'Rua das Flores, 15', 'Sao Joao da Madeira', 'COM_ORCAMENTO'),
    (2, 2, 'Instalacao de iluminacao', 'Pretendo instalar dois candeeiros na sala.', 'Avenida da Liberdade, 42', 'Santa Maria da Feira', 'ABERTO');


INSERT INTO Orcamentos
    (pedido_id, profissional_id, descricao, valor, estado)
VALUES
    (1, 1, 'Deslocacao e reparacao da torneira.', 55.00, 'PENDENTE'),
    (2, 2, 'Instalacao de dois candeeiros.', 70.00, 'PENDENTE');


INSERT INTO Agendamentos
    (pedido_id, orcamento_id, data_agendada, hora, estado)
VALUES
    (1, 1, CURRENT_DATE + 5, '10:00', 'MARCADO');


INSERT INTO Pagamentos
    (agendamento_id, valor, metodo_pagamento, estado, data_pagamento)
VALUES
    (1, 55.00, 'CARTAO', 'PAGO', CURRENT_DATE);


INSERT INTO Avaliacoes
    (cliente_id, profissional_id, classificacao, comentario)
VALUES
    (1, 1, 5, 'Servico rapido e profissional.');


INSERT INTO Mensagens
    (remetente_id, destinatario_id, mensagem)
VALUES
    (3, 5, 'Bom dia! Tem disponibilidade esta semana?'),
    (5, 3, 'Bom dia! Sim, tenho disponibilidade na quinta-feira.');

-- NOTIFICACOES
INSERT INTO Notificacoes (utilizador_id, titulo, mensagem)
VALUES
    (3, 'Novo orcamento', 'Recebeste um novo orcamento para o teu pedido.'),
    (6, 'Novo pedido', 'Existe um novo pedido de eletricidade.');


INSERT INTO Favoritos (cliente_id, profissional_id)
VALUES
    (1, 1),
    (2, 2);


INSERT INTO Historico (utilizador_id, atividade)
VALUES
    (1, 'Administrador iniciou sessao.'),
    (3, 'Cliente criou um pedido.'),
    (5, 'Profissional enviou um orcamento.');
