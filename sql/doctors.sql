BEGIN;

INSERT INTO specialties (name)
VALUES ('Терапия'), ('Кардиология'), ('Неврология'), ('Офтальмология');

INSERT INTO doctors (full_name, email, specialty_id)
VALUES ('Андреева Ирина Юрьевна', 'andreeva@example.org', 1),
       ('Смирнов Алексей Петрович', 'smirnov@example.org', 2),
       ('Попова Анна Викторовна', 'popova@example.org', 3),
       ('Ким Олег Игоревич', 'kim@example.org', 4),
       ('Павлов Михаил Олегович', 'pavlov@example.org', 1),
       ('Воронова Ольга Олеговна', 'voronova@example.org', 2),
       ('Соколов Виктор Сергеевич', 'sokolov@example.org', 3),
       ('Иванова Дарья Романовна', 'ivanova@example.org', 4);

COMMIT;
