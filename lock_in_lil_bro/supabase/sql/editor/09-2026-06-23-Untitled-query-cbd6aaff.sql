-- Enable RLS if not already enabled
ALTER TABLE profiles ENABLE ROW LEVEL SECURITY;
ALTER TABLE events ENABLE ROW LEVEL SECURITY;

-- Allow anonymous/authenticated users to create their own profile
CREATE POLICY "Allow own profile insert" ON profiles
  FOR INSERT WITH CHECK (auth.uid() = id);

CREATE POLICY "Allow own profile select" ON profiles
  FOR SELECT USING (auth.uid() = id);

CREATE POLICY "Allow own profile update" ON profiles
  FOR UPDATE USING (auth.uid() = id);

-- Allow users to work with their own events
CREATE POLICY "Allow own event insert" ON events
  FOR INSERT WITH CHECK (auth.uid() = user_id);

CREATE POLICY "Allow own event select" ON events
  FOR SELECT USING (auth.uid() = user_id);

CREATE POLICY "Allow own event update" ON events
  FOR UPDATE USING (auth.uid() = user_id);

CREATE POLICY "Allow own event delete" ON events
  FOR DELETE USING (auth.uid() = user_id);