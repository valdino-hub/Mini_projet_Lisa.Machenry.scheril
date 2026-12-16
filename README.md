# Mini_projet_Lisa.Machenry.scheril
projet E6
Partie 0 — Conception : Projet 3 — Sécurisation Data House
Équipe :

LOBE Mac-Henry
BEAUD-LYH Scheril
FOULIARD Lisa
1. Schéma de la pile
flowchart LR
    Nav["Navigateur (Client)"] -->|"GET / et GET /api/* (port 8080)"| Site["site (nginx:alpine)<br/>Port publié : 8080:80"]
    Simu["Simulateur / Tests (curl + X-Jeton)"] -->|"POST /api/*.php (port 8080)"| Site
    Site -->|"/api/* → FastCGI / HTTP interne"| Api["api (php:8.4-apache + pdo_pgsql)<br/>Aucun port publié"]
    Api -->|"PDO PostgreSQL (port 5432)"| Bd["bd (postgres:16-alpine)<br/>Aucun port publié<br/>Healthcheck : pg_isready"]
    Bd --- Vol[("Volume nommé :<br/>bd_donnees")]
Réseau : réseau Docker Compose par défaut reliant site, api et bd.
Port publié : seul site publie le port 8080 sur la machine hôte.
Volume : bd_donnees monté sur /var/lib/postgresql/data ; scripts ./bd montés dans /docker-entrypoint-initdb.d.
2. Contrat d'API
Route de santé
GET /api/sante.php
200 : {"statut": "ok", "bd": "ok"}
503 : {"erreur": "Base de données indisponible"}
Ressource 1 : acces (LOBE Mac-Henry)
Route : /api/acces.php
GET /api/acces.php?limite=20 (limite : entier de 1 à 100, 20 par défaut, 400 sinon)
200 :
{
  "donnees": [
    {
      "id": 1,
      "badge": "A1B2C3D4",
      "porte": "principale",
      "decision": "accorde",
      "mesure_le": "2026-12-14T10:05:00+01:00"
    }
  ],
  "indicateur": {
    "refus_derniere_heure": 1,
    "alerte": false
  }
}
POST /api/acces.php (en-tête X-Jeton obligatoire)
Corps JSON :
{
  "badge": "A1B2C3D4",
  "porte": "principale",
  "decision": "accorde"
}
Validation :
badge : chaîne de 8 à 20 caractères hexadécimaux en majuscules (^[0-9A-F]{8,20}$)
porte : "principale" ou "baie"
decision : "accorde" ou "refuse"
201 : {"id": 4}
Ressource 2 : salle (BEAUD-LYH Scheril)
Route : /api/salle.php
GET /api/salle.php?limite=20
200 :
{
  "donnees": [
    {
      "id": 1,
      "temperature_c": 21.5,
      "humidite_pct": 45.0,
      "presence": true,
      "mesure_le": "2026-12-14T10:05:00+01:00"
    }
  ],
  "indicateur": {
    "alerte": false,
    "derniere_temperature_c": 21.5
  }
}
POST /api/salle.php (en-tête X-Jeton obligatoire)
Corps JSON :
{
  "temperature_c": 21.5,
  "humidite_pct": 45.0,
  "presence": true
}
Validation :
temperature_c : décimal entre -10 et 60
humidite_pct : décimal entre 0 et 100
presence : booléen (true ou false)
201 : {"id": 4}
Ressource 3 : alerte_reseau (FOULIARD Lisa)
Route : /api/alerte_reseau.php
GET /api/alerte_reseau.php?limite=20
200 :
{
  "donnees": [
    {
      "id": 1,
      "type": "scan",
      "ip_source": "192.168.1.50",
      "gravite": 3,
      "mesure_le": "2026-12-14T10:05:00+01:00"
    }
  ],
  "indicateur": {
    "alertes_gravite_3_derniere_heure": 2,
    "top_sources": ["192.168.1.50", "10.0.0.12", "172.16.0.5"]
  }
}
POST /api/alerte_reseau.php (en-tête X-Jeton obligatoire)
Corps JSON :
{
  "type": "scan",
  "ip_source": "192.168.1.50",
  "gravite": 3
}
Validation :
type : "scan", "force_brute", "deni_service" ou "autre"
ip_source : adresse IPv4 ou IPv6 valide
gravite : entier de 1 à 3
201 : {"id": 4}
3. Les tables SQL
-- Étudiant 1 : acces
CREATE TABLE acces (
    id SERIAL PRIMARY KEY,
    badge VARCHAR(20) NOT NULL CHECK (badge ~ '^[0-9A-F]{8,20}$'),
    porte VARCHAR(20) NOT NULL CHECK (porte IN ('principale', 'baie')),
    decision VARCHAR(10) NOT NULL CHECK (decision IN ('accorde', 'refuse')),
    mesure_le TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- Étudiant 2 : salle
CREATE TABLE salle (
    id SERIAL PRIMARY KEY,
    temperature_c NUMERIC(5,2) NOT NULL CHECK (temperature_c BETWEEN -10 AND 60),
    humidite_pct NUMERIC(5,2) NOT NULL CHECK (humidite_pct BETWEEN 0 AND 100),
    presence BOOLEAN NOT NULL,
    mesure_le TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- Étudiant 3 : alerte_reseau
CREATE TABLE alerte_reseau (
    id SERIAL PRIMARY KEY,
    type VARCHAR(20) NOT NULL CHECK (type IN ('scan', 'force_brute', 'deni_service', 'autre')),
    ip_source INET NOT NULL,
    gravite INTEGER NOT NULL CHECK (gravite BETWEEN 1 AND 3),
    mesure_le TIMESTAMPTZ NOT NULL DEFAULT now()
);
4. Maquette du tableau de bord
Le tableau de bord affiche un en-tête avec l'état de santé global (/api/sante.php) et 3 cartes rafraîchies toutes les 10 secondes :

Carte Accès (acces) :
Indicateur : nombre de refus sur la dernière heure (en rouge/alerte si ≥ 3).
Tableau : 5 dernières mesures (badge, porte, decision, heure).
Carte Salle (salle) :
Indicateur : dernière température (en rouge/alerte si hors de [18, 27] °C).
Tableau : 5 dernières mesures (temperature_c, humidite_pct, presence, heure).
Carte Alertes réseau (alerte_reseau) :
Indicateur : nombre d'alertes de gravité 3 sur la dernière heure + top 3 des adresses IP sources.
Tableau : 5 dernières mesures (type, ip_source, gravite, heure).
Comportement en cas d'erreur : si une ressource ne répond pas, seule sa carte affiche un message d'erreur explicite (« Indisponible ») ; les autres cartes continuent de se rafraîchir normalement.

5. Répartition de l'équipe
Étudiant	Pièce d'infrastructure	Ressource
1 · LOBE Mac-Henry	docker-compose.yml, .env.exemple, .gitignore, README.md	acces
2 · BEAUD-LYH Scheril	bd/*.sql, api/Dockerfile, api/commun.php, api/sante.php	salle
3 · FOULIARD Lisa	site/nginx.conf, site/index.html, site/style.css, site/js/commun.js, simulateur/envoyer.sh, tests.sh	alerte_reseau
