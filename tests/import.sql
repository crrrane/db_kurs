BEGIN;

CALL import_patients('Прикрепление', '[
    {"card_number":"ИМ-001","full_name":"Зорина Анна Олеговна","birth_date":"1986-09-10","phone":"+70000001111"},
    {"card_number":"ИМ-002","full_name":"Серов Артём Ильич","birth_date":"1985-02-29","phone":"+70000002222"},
    {"card_number":"ИМ-003","full_name":"Ветров Пётр Юрьевич","birth_date":"1990-03-10","phone":"123"}
]');

SELECT card_number, full_name FROM patients WHERE card_number LIKE 'ИМ-%';
SELECT row_number, error_code, reason FROM import_errors
WHERE batch_name = 'Прикрепление'
ORDER BY row_number;

ROLLBACK;
