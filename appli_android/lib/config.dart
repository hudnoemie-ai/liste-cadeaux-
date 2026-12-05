const supabaseUrl = 'https://tbcbhjchnfadyflmaffx.supabase.co';
const supabaseAnonKey = 'sb_publishable_Fyql4HBw2uqyHqi200MrqA_ynmtDzW2';
bool get configOk => !supabaseUrl.contains('A_REMPLACER') && !supabaseAnonKey.contains('A_REMPLACER');
