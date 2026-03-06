// VITE_API_URL for prod. In dev, '' uses Vite proxy → localhost:3000
const API_BASE = (import.meta.env.VITE_API_URL || (import.meta.env.DEV ? '' : 'http://localhost:3000')).replace(/\/$/, '')

const TOKEN_KEY = 'expense_tracker_access_token'
const REFRESH_KEY = 'expense_tracker_refresh_token'

export function getAccessToken() {
  return localStorage.getItem(TOKEN_KEY)
}

export function getRefreshToken() {
  return localStorage.getItem(REFRESH_KEY)
}

export function setTokens(accessToken, refreshToken) {
  if (accessToken) localStorage.setItem(TOKEN_KEY, accessToken)
  if (refreshToken) localStorage.setItem(REFRESH_KEY, refreshToken)
}

export function clearTokens() {
  localStorage.removeItem(TOKEN_KEY)
  localStorage.removeItem(REFRESH_KEY)
}

async function refreshAccessToken() {
  const refreshToken = getRefreshToken()
  if (!refreshToken) throw new Error('No refresh token')

  const res = await fetch(`${API_BASE}/api/auth/refresh`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ refreshToken }),
  })
  if (!res.ok) {
    clearTokens()
    throw new Error('Session expired')
  }
  const { accessToken } = await res.json()
  localStorage.setItem(TOKEN_KEY, accessToken)
  return accessToken
}

async function request(path, opts = {}) {
  let token = getAccessToken()

  const doRequest = (t) => {
    const headers = {
      'Content-Type': 'application/json',
      ...opts.headers,
    }
    if (t) headers.Authorization = `Bearer ${t}`

    return fetch(`${API_BASE}${path}`, {
      ...opts,
      headers: { ...headers, ...opts.headers },
    })
  }

  let res = await doRequest(token)

  if (res.status === 401 && token) {
    try {
      token = await refreshAccessToken()
      res = await doRequest(token)
    } catch {
      clearTokens()
      window.dispatchEvent(new CustomEvent('auth:session-expired'))
      throw new Error('Session expired')
    }
  }

  return res
}

export const api = {
  async authRegister(name, email, password) {
    const res = await fetch(`${API_BASE}/api/auth/register`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ name, email, password }),
    })
    const data = await res.json().catch(() => ({}))
    if (!res.ok) throw new Error(data.error || 'Registration failed')
    return data
  },

  async authLogin(email, password) {
    const res = await fetch(`${API_BASE}/api/auth/login`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ email, password }),
    })
    const data = await res.json().catch(() => ({}))
    if (!res.ok) throw new Error(data.error || 'Invalid credentials')
    return data
  },

  async authLogout() {
    const token = getAccessToken()
    if (token) {
      await fetch(`${API_BASE}/api/auth/logout`, {
        method: 'POST',
        headers: { Authorization: `Bearer ${token}` },
      }).catch(() => {})
    }
    clearTokens()
  },

  async authMe() {
    const res = await request('/api/auth/me')
    if (!res.ok) return null
    return res.json()
  },

  async putProfile(body) {
    const res = await request('/api/auth/me', {
      method: 'PATCH',
      body: JSON.stringify(body),
    })
    if (!res.ok) return null
    return res.json()
  },

  async getTransactions(search) {
    const q = search ? `?search=${encodeURIComponent(search)}` : ''
    const res = await request(`/api/transactions${q}`)
    if (!res.ok) throw new Error('Failed to load transactions')
    const data = await res.json()
    return data.transactions || []
  },

  async addTransaction(body) {
    const res = await request('/api/transactions', {
      method: 'POST',
      body: JSON.stringify(body),
    })
    if (!res.ok) {
      const err = await res.json().catch(() => ({}))
      throw new Error(err.error || 'Failed to add transaction')
    }
    const data = await res.json()
    return data.transaction
  },

  async updateTransaction(id, body) {
    const res = await request(`/api/transactions/${id}`, {
      method: 'PUT',
      body: JSON.stringify(body),
    })
    if (!res.ok) {
      const err = await res.json().catch(() => ({}))
      throw new Error(err.error || 'Failed to update transaction')
    }
    const data = await res.json()
    return data.transaction
  },

  async deleteTransaction(id) {
    const res = await request(`/api/transactions/${id}`, {
      method: 'DELETE',
    })
    if (!res.ok) {
      const err = await res.json().catch(() => ({}))
      throw new Error(err.error || 'Failed to delete transaction')
    }
  },

  async getBudget() {
    const res = await request('/api/budget')
    if (!res.ok) return null
    return res.json()
  },

  async putBudget(body) {
    const res = await request('/api/budget', {
      method: 'PUT',
      body: JSON.stringify(body),
    })
    if (!res.ok) throw new Error('Failed to save budget')
    return res.json()
  },
}
