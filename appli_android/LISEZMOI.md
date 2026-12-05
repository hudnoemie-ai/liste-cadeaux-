# Mes cadeaux (Android)

Appli de listes de cadeaux partagées en famille, en temps réel.

## Mise en route (une seule fois)

1. Crée un projet sur supabase.com (région Europe).
2. *SQL Editor* → colle tout le contenu de `supabase/schema.sql` → **Run**.
3. *Authentication → Providers → Email* : désactive **Confirm email** (sinon chacun doit valider un mail avant de se connecter).
4. *Project Settings → API* : copie l'**URL du projet** et la clé **anon public** dans `lib/config.dart`.
5. Chaque modification poussée sur GitHub reconstruit l'APK automatiquement (onglet *Actions*), puis il apparaît dans *Releases*.

## Installer sur Android

Ouvrir la dernière *Release* du dépôt, télécharger `app-release.apk`, l'ouvrir, et autoriser l'installation depuis cette source quand Android le demande.
