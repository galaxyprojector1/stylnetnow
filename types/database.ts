export type Json =
  | string
  | number
  | boolean
  | null
  | { [key: string]: Json | undefined }
  | Json[]

export type Database = {
  public: {
    Tables: {
      mp_customers: {
        Row: {
          balance: number | null
          company_name: string
          contact_name: string | null
          created_at: string | null
          departments: string[] | null
          email: string
          id: string
          phone: string | null
          updated_at: string | null
          user_id: string | null
        }
        Insert: {
          balance?: number | null
          company_name: string
          contact_name?: string | null
          created_at?: string | null
          departments?: string[] | null
          email: string
          id?: string
          phone?: string | null
          updated_at?: string | null
          user_id?: string | null
        }
        Update: {
          balance?: number | null
          company_name?: string
          contact_name?: string | null
          created_at?: string | null
          departments?: string[] | null
          email?: string
          id?: string
          phone?: string | null
          updated_at?: string | null
          user_id?: string | null
        }
      }
      mp_leads: {
        Row: {
          activity: string
          created_at: string | null
          department: string
          id: string
          price: number
          sold_at: string | null
          source_id: number
          status: string
        }
        Insert: {
          activity: string
          created_at?: string | null
          department: string
          id?: string
          price: number
          sold_at?: string | null
          source_id: number
          status?: string
        }
        Update: {
          activity?: string
          created_at?: string | null
          department?: string
          id?: string
          price?: number
          sold_at?: string | null
          source_id?: number
          status?: string
        }
      }
      mp_purchases: {
        Row: {
          created_at: string | null
          customer_id: string
          id: string
          lead_id: string
          price_paid: number
          transaction_id: string | null
        }
        Insert: {
          created_at?: string | null
          customer_id: string
          id?: string
          lead_id: string
          price_paid: number
          transaction_id?: string | null
        }
        Update: {
          created_at?: string | null
          customer_id?: string
          id?: string
          lead_id?: string
          price_paid?: number
          transaction_id?: string | null
        }
      }
      mp_transactions: {
        Row: {
          amount: number
          balance_after: number
          created_at: string | null
          customer_id: string
          description: string | null
          id: string
          reference: string | null
          type: string
        }
        Insert: {
          amount: number
          balance_after: number
          created_at?: string | null
          customer_id: string
          description?: string | null
          id?: string
          reference?: string | null
          type: string
        }
        Update: {
          amount?: number
          balance_after?: number
          created_at?: string | null
          customer_id?: string
          description?: string | null
          id?: string
          reference?: string | null
          type?: string
        }
      }
      LEADS_TO_SYNC: {
        Row: {
          activite: string | null
          code_postal: string | null
          compte: string | null
          created_at: string | null
          date_collecte: string | null
          email: string | null
          formulaire_id: string | null
          id: number
          lead_id: number | null
          nom: string | null
          source: string | null
          synced: boolean | null
          synced_at: string | null
          tel: string | null
        }
      }
    }
    Functions: {
      purchase_lead: {
        Args: { p_customer_id: string; p_lead_id: string }
        Returns: Json
      }
    }
  }
}

// Helper types
export type Customer = Database['public']['Tables']['mp_customers']['Row']
export type Lead = Database['public']['Tables']['mp_leads']['Row']
export type Purchase = Database['public']['Tables']['mp_purchases']['Row']
export type Transaction = Database['public']['Tables']['mp_transactions']['Row']
