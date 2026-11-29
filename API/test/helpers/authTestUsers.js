const users = new Map();

const rememberAuthTestUser = (id, role) => {
  users.set(id, { id, role, is_active: true });
};

const authTestUserResult = (sql, params = []) => {
  if (
    typeof sql !== "string" ||
    sql.trim() !== "SELECT id, role, is_active FROM users WHERE id = $1"
  ) {
    return null;
  }

  const user = users.get(params[0]);
  return { rows: user ? [{ ...user }] : [] };
};

module.exports = { rememberAuthTestUser, authTestUserResult };
