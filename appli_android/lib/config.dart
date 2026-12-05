// À remplir avec les valeurs de ton projet Supabase
// (Project Settings → API). La clé "anon public" est faite pour être publique.
const supabaseUrl = 'A_REMPLACER_URL';
const supabaseAnonKey = 'A_REMPLACER_CLE';

bool get configOk =>
    !supabaseUrl.contains('A_REMPLACER') && !supabaseAnonKey.contains('A_REMPLACER');
