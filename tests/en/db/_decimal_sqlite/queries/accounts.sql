-- name: Ordered :many
SELECT * FROM accounts ORDER BY balance, id;

-- name: WithBalance :many
SELECT * FROM accounts WHERE balance = :value;

-- name: Deposit :execrows
UPDATE accounts SET balance = balance + :amount WHERE id = :id;

-- name: Covered :many
SELECT * FROM accounts WHERE balance - :amount >= 0 ORDER BY balance;
