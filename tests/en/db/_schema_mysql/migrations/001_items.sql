CREATE TABLE items (
    id INT AUTO_INCREMENT PRIMARY KEY,
    code CHAR(36) NOT NULL,
    ticket CHAR(26) NOT NULL,
    name VARCHAR(64) NOT NULL,
    off SMALLINT NOT NULL,
    big BIGINT NOT NULL,
    price DOUBLE NOT NULL,
    live TINYINT(1) NOT NULL,
    `full note` TEXT,
    UNIQUE KEY u_code (code),
    UNIQUE KEY u_name (name, off),
    KEY k_ticket (ticket)
);
