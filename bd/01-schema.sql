CREATE TABLE utilisateur {
    id INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    psedo VARCHAR(50) NOT NULL UNIQUE,
    mot_de_passe VARCHAR(255) NOT NULL CHECK (LENGTH(mot_de_passe) =< 12),
    role VARCHAR(20) NOT NULL DEFAULT 'user'
        CHECK (role('user', 'admin'))
}

