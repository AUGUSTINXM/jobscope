# JobScope IA

**Trouver les offres d'emploi IA qui correspondent vraiment à un profil, et comprendre pourquoi.**

JobScope IA est un système RAG (*Retrieval-Augmented Generation*). L'utilisateur décrit son profil en quelques lignes. Le système retrouve les 5 offres les plus proches par recherche sémantique, puis un LLM explique pour chacune pourquoi elle correspond et ce qu'il faudrait renforcer.

🔗 **Démo en ligne :** https://n8n.jedha.co/form/44b9cf0b-f3fb-489b-84c3-87611247e116

Projet réalisé pour le Demo Day de la formation Jedha (promotion Essentials aie-ft-06, décembre 2026).

---

## Architecture

Le projet repose sur deux workflows n8n et une base vectorielle Supabase.

```
INGESTION (une fois)
Adzuna API ─► nettoyage ─► dédoublonnage ─► filtre stages ─► embeddings ─► Supabase (pgvector)

RECHERCHE (à chaque requête)
Profil ─► embedding ─► match_offers (top 5, cosinus) ─► LLM ─► validation ─► page de résultats
          └──────── Retrieval ────────┘  └─ Augmented + Generation ─┘
```

### 1. Ingestion des offres (`workflows/ingestion.json`)

| Étape | Nœud n8n | Résultat |
| --- | --- | --- |
| 5 requêtes par mot-clé (IA générative, AI engineer, data scientist IA, chef de projet IA, machine learning) | Code + HTTP Request (Adzuna) | 250 offres |
| Aplatissement des champs (titre, entreprise, lieu, salaire, description) | Split Out + Edit Fields | 250 |
| Dédoublonnage sur titre + entreprise + lieu | Remove Duplicates | 229 (21 doublons) |
| Exclusion des stages et alternances | Filter | 192 (37 exclues) |
| Vectorisation (`text-embedding-3-small`, 1536 dimensions) | HTTP Request | 192 embeddings |
| Insertion en base | Supabase | 192 offres |

Pour la robustesse : les appels Adzuna et embeddings passent par du batching et du retry (gestion des erreurs 429), et l'insertion s'arrête en cas d'erreur.

### 2. Recherche RAG (`workflows/recherche.json`)

1. **Formulaire** : l'utilisateur décrit son profil en texte libre.
2. **Embedding du profil** avec le même modèle que les offres.
3. **Retrieval** : appel RPC à la fonction SQL `match_offers`, qui renvoie les 5 offres les plus proches (similarité cosinus).
4. **Generation** : `gpt-4o-mini` (température 0) reçoit le profil et les 5 offres. Le prompt lui interdit d'utiliser autre chose que le texte fourni et impose une sortie JSON (`pourquoi`, `a_renforcer` par offre).
5. **Validation** : le JSON est parsé et chaque analyse est rattachée à son offre par `id`. Une offre inventée par le LLM est écartée.
6. **Affichage** : page de résultats avec titre, entreprise, lieu, salaire, % de correspondance et explication.

---

## Choix techniques

- **Pourquoi un RAG ?** Un LLM seul ne connaît pas les offres du moment et peut en inventer. Ici, il n'explique que des offres réelles retrouvées en base.
- **Pas de chunking.** Une offre représente environ 150 tokens : une offre = un vecteur.
- **Critères flous vs critères stricts.** L'embedding gère le sens (métier, compétences). Les critères stricts (ville, salaire) relèvent d'un filtre SQL, prévu en v2.
- **Pas de LLM à l'ingestion.** Le nettoyage est déterministe (règles n8n), donc moins coûteux et reproductible.

---

## Structure du dépôt

```
sql/
  01_create_offers.sql     # table offers + extension pgvector + droits
  02_match_offers.sql      # fonction de recherche par similarité
workflows/
  ingestion.json           # workflow n8n d'ingestion
  recherche.json           # workflow n8n de recherche RAG
```

## Reproduire le projet

1. **Supabase** : exécuter `sql/01_create_offers.sql` puis `sql/02_match_offers.sql` dans l'éditeur SQL.
2. **n8n** : importer les deux fichiers de `workflows/`.
3. **Identifiants** (à créer dans n8n, jamais dans le code) :
   - Adzuna : `app_id` en paramètre, `app_key` en credential *Query Auth* ([developer.adzuna.com](https://developer.adzuna.com/)) ;
   - API d'embeddings et LLM compatible OpenAI ;
   - Supabase : URL du projet + clé secrète (credential *Supabase API*).
4. Lancer le workflow d'ingestion, puis publier le workflow de recherche.

---

## Limites et pistes d'amélioration

- **Ville non filtrée** : une ville saisie dans le profil n'influence que faiblement le résultat. Piste : ajouter un paramètre `filter_location` à `match_offers`.
- **Descriptions tronquées** : l'API Adzuna renvoie 500 caractères maximum par description.
- **Volume** : 192 offres. Piste : ingestion planifiée (cron) et sources supplémentaires.
- **Évaluation** : grille préparée (precision@5, accord entre annotateurs, fidélité des explications, cas hors IA), mesures en cours.

---

## Stack

n8n · Supabase (PostgreSQL + pgvector) · OpenAI `text-embedding-3-small` et `gpt-4o-mini` (via LiteLLM) · API Adzuna
