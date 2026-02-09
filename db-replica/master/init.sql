-- ===========================================
-- Schema et donnees fictives pour le POC
-- ===========================================

-- Table des utilisateurs
CREATE TABLE users (
    id SERIAL PRIMARY KEY,
    name VARCHAR(100) NOT NULL,
    email VARCHAR(150) UNIQUE NOT NULL,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- Table des commandes
CREATE TABLE orders (
    id SERIAL PRIMARY KEY,
    user_id INTEGER REFERENCES users(id),
    product VARCHAR(200) NOT NULL,
    amount DECIMAL(10, 2) NOT NULL,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- Insertion des utilisateurs
INSERT INTO users (name, email) VALUES
    ('Alice Dupont', 'alice.dupont@example.com'),
    ('Bob Martin', 'bob.martin@example.com'),
    ('Charlie Leroy', 'charlie.leroy@example.com'),
    ('Diana Moreau', 'diana.moreau@example.com'),
    ('Emile Bernard', 'emile.bernard@example.com'),
    ('Fanny Petit', 'fanny.petit@example.com'),
    ('Guillaume Roux', 'guillaume.roux@example.com'),
    ('Helene Simon', 'helene.simon@example.com'),
    ('Ines Laurent', 'ines.laurent@example.com'),
    ('Julien Thomas', 'julien.thomas@example.com');

-- Insertion des commandes
INSERT INTO orders (user_id, product, amount) VALUES
    (1, 'Laptop Dell XPS 15', 1299.99),
    (1, 'Souris Logitech MX Master', 89.99),
    (2, 'Clavier Mecanique', 149.99),
    (2, 'Ecran 27 pouces 4K', 449.99),
    (3, 'Casque Sony WH-1000XM5', 349.99),
    (3, 'Webcam Logitech C920', 79.99),
    (4, 'Disque SSD 1To', 89.99),
    (4, 'Cable USB-C', 12.99),
    (4, 'Hub USB-C 7 ports', 49.99),
    (5, 'Laptop MacBook Air M2', 1199.99),
    (5, 'AirPods Pro', 279.99),
    (6, 'Tablette iPad Air', 699.99),
    (7, 'Imprimante Laser', 199.99),
    (7, 'Ramette Papier A4', 8.99),
    (8, 'Station d accueil USB-C', 179.99),
    (8, 'Tapis de souris XXL', 24.99),
    (9, 'Chaise ergonomique', 399.99),
    (9, 'Support ecran', 39.99),
    (10, 'Batterie externe 20000mAh', 34.99),
    (10, 'Cle USB 128Go', 19.99);
