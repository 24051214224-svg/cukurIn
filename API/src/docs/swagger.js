const swaggerJsdoc = require("swagger-jsdoc");

const response = (description) => ({
  description,
  content: {
    "application/json": {
      schema: { $ref: "#/components/schemas/ApiResponse" },
    },
  },
});

const jsonRequestBody = (schema) => ({
  required: true,
  content: {
    "application/json": { schema },
  },
});

const swaggerSpec = swaggerJsdoc({
  definition: {
    openapi: "3.0.3",
    info: {
      title: "CukurIn API",
      version: "1.0.0",
      description: "REST API untuk reservasi dan pengelolaan barbershop CukurIn.",
    },
    servers: [
      {
        url: process.env.API_BASE_URL || "http://localhost:3000",
      },
    ],
    tags: [
      { name: "Health" },
      { name: "Authentication" },
      { name: "Services" },
      { name: "Hairstyles" },
      { name: "Barbers" },
      { name: "Portfolios" },
      { name: "Notifications" },
      { name: "Bookings" },
      { name: "Vouchers" },
      { name: "Queues" },
      { name: "Reviews" },
      { name: "Loyalty" },
    ],
    components: {
      securitySchemes: {
        bearerAuth: {
          type: "http",
          scheme: "bearer",
          bearerFormat: "JWT",
        },
      },
      schemas: {
        ApiResponse: {
          type: "object",
          properties: {
            success: { type: "boolean" },
            message: { type: "string" },
            data: {},
          },
        },
        RegisterRequest: {
          type: "object",
          required: ["full_name", "email", "phone_number", "password"],
          properties: {
            full_name: { type: "string", minLength: 3 },
            email: { type: "string", format: "email" },
            phone_number: { type: "string", minLength: 10, maxLength: 20 },
            password: { type: "string", minLength: 8 },
          },
        },
        LoginRequest: {
          type: "object",
          required: ["email", "password"],
          properties: {
            email: { type: "string", format: "email" },
            password: { type: "string" },
          },
        },
        ServiceRequest: {
          type: "object",
          required: ["service_name", "price", "duration_minutes"],
          properties: {
            service_name: { type: "string" },
            description: { type: "string", nullable: true },
            price: { type: "number", minimum: 0 },
            duration_minutes: { type: "integer", minimum: 1 },
          },
        },
        HairstyleWriteRequest: {
          type: "object",
          required: ["hairstyle_name", "face_shape", "hair_type"],
          additionalProperties: false,
          properties: {
            hairstyle_name: { type: "string", minLength: 1, maxLength: 100 },
            description: { type: "string", nullable: true },
            image_url: {
              type: "string",
              format: "uri",
              nullable: true,
              description:
                "URL foto HTTP/HTTPS; upload file tidak disediakan oleh API.",
            },
            face_shape: {
              type: "string",
              enum: [
                "oval",
                "round",
                "square",
                "heart",
                "oblong",
                "diamond",
                "all",
              ],
            },
            hair_type: {
              type: "string",
              enum: ["straight", "wavy", "curly", "coily", "all"],
            },
          },
        },
        HairstyleUpdateRequest: {
          type: "object",
          required: ["hairstyle_name", "face_shape", "hair_type"],
          additionalProperties: false,
          properties: {
            hairstyle_name: { type: "string", minLength: 1, maxLength: 100 },
            description: { type: "string", nullable: true },
            image_url: {
              type: "string",
              format: "uri",
              nullable: true,
              description:
                "URL foto HTTP/HTTPS; upload file tidak disediakan oleh API.",
            },
            face_shape: {
              type: "string",
              enum: [
                "oval",
                "round",
                "square",
                "heart",
                "oblong",
                "diamond",
                "all",
              ],
            },
            hair_type: {
              type: "string",
              enum: ["straight", "wavy", "curly", "coily", "all"],
            },
            is_active: { type: "boolean" },
          },
        },
        HairstyleRecommendation: {
          type: "object",
          required: [
            "id",
            "hairstyle_name",
            "description",
            "image_url",
            "face_shape",
            "hair_type",
          ],
          properties: {
            id: { type: "string", format: "uuid" },
            hairstyle_name: { type: "string" },
            description: { type: "string", nullable: true },
            image_url: { type: "string", nullable: true },
            face_shape: { type: "string" },
            hair_type: { type: "string" },
          },
        },
        HairstyleRecommendationResponse: {
          type: "object",
          required: ["success", "message", "data"],
          properties: {
            success: { type: "boolean" },
            message: { type: "string" },
            data: {
              type: "array",
              items: { $ref: "#/components/schemas/HairstyleRecommendation" },
            },
          },
        },
        BarberRequest: {
          type: "object",
          required: ["full_name", "email", "phone_number", "password"],
          properties: {
            full_name: { type: "string", minLength: 3, maxLength: 100 },
            email: { type: "string", format: "email", maxLength: 150 },
            phone_number: { type: "string", minLength: 10, maxLength: 20 },
            password: {
              type: "string",
              minLength: 8,
              maxLength: 72,
              description: "Maksimal 72 byte sebelum di-hash dengan bcrypt.",
            },
            profile_photo_url: { type: "string", format: "uri", nullable: true },
            bio: { type: "string", maxLength: 2000, nullable: true },
            experience_years: { type: "integer", minimum: 0, default: 0 },
            is_available: { type: "boolean", default: true },
          },
        },
        BarberUpdateRequest: {
          type: "object",
          minProperties: 1,
          properties: {
            full_name: { type: "string", minLength: 3, maxLength: 100 },
            email: { type: "string", format: "email", maxLength: 150 },
            phone_number: { type: "string", minLength: 10, maxLength: 20 },
            password: { type: "string", minLength: 8, maxLength: 72 },
            profile_photo_url: { type: "string", format: "uri", nullable: true },
            bio: { type: "string", maxLength: 2000, nullable: true },
            experience_years: { type: "integer", minimum: 0 },
            is_available: { type: "boolean" },
            is_active: { type: "boolean" },
          },
        },
        Portfolio: {
          type: "object",
          required: [
            "id",
            "barber_id",
            "title",
            "image_url",
            "created_at",
            "updated_at",
          ],
          properties: {
            id: { type: "string", format: "uuid" },
            barber_id: { type: "string", format: "uuid" },
            title: { type: "string", maxLength: 150 },
            description: { type: "string", nullable: true },
            image_url: { type: "string", format: "uri" },
            created_at: { type: "string", format: "date-time" },
            updated_at: { type: "string", format: "date-time" },
          },
        },
        PortfolioWriteRequest: {
          type: "object",
          required: ["title", "image_url"],
          additionalProperties: false,
          properties: {
            title: { type: "string", minLength: 1, maxLength: 150 },
            description: { type: "string", nullable: true },
            image_url: {
              type: "string",
              format: "uri",
              description: "URL absolut dengan protokol HTTP atau HTTPS.",
            },
          },
        },
        Notification: {
          type: "object",
          required: [
            "id",
            "title",
            "message",
            "notification_type",
            "is_read",
            "created_at",
          ],
          properties: {
            id: { type: "string", format: "uuid" },
            title: { type: "string", maxLength: 150 },
            message: { type: "string" },
            notification_type: {
              type: "string",
              enum: ["booking", "queue", "payment", "promotion", "system"],
            },
            is_read: { type: "boolean" },
            created_at: { type: "string", format: "date-time" },
          },
        },
        NotificationListResponse: {
          type: "object",
          required: ["success", "message", "data"],
          properties: {
            success: { type: "boolean" },
            message: { type: "string" },
            data: {
              type: "object",
              required: ["notifications", "pagination"],
              properties: {
                notifications: {
                  type: "array",
                  items: { $ref: "#/components/schemas/Notification" },
                },
                pagination: {
                  type: "object",
                  required: ["limit", "offset"],
                  properties: {
                    limit: { type: "integer", minimum: 1, maximum: 100 },
                    offset: {
                      type: "integer",
                      minimum: 0,
                      maximum: 1_000_000,
                    },
                  },
                },
              },
            },
          },
        },
        NotificationResponse: {
          type: "object",
          required: ["success", "message", "data"],
          properties: {
            success: { type: "boolean" },
            message: { type: "string" },
            data: { $ref: "#/components/schemas/Notification" },
          },
        },
        ScheduleRequest: {
          type: "object",
          required: ["day_of_week", "start_time", "end_time"],
          properties: {
            day_of_week: {
              type: "integer",
              minimum: 0,
              maximum: 6,
              description: "0 = Minggu, 6 = Sabtu.",
            },
            start_time: {
              type: "string",
              pattern: "^([01][0-9]|2[0-3]):[0-5][0-9](:[0-5][0-9])?$",
            },
            end_time: {
              type: "string",
              pattern: "^([01][0-9]|2[0-3]):[0-5][0-9](:[0-5][0-9])?$",
            },
            is_available: { type: "boolean", default: true },
          },
        },
        ScheduleUpdateRequest: {
          type: "object",
          minProperties: 1,
          properties: {
            day_of_week: { type: "integer", minimum: 0, maximum: 6 },
            start_time: {
              type: "string",
              pattern: "^([01][0-9]|2[0-3]):[0-5][0-9](:[0-5][0-9])?$",
            },
            end_time: {
              type: "string",
              pattern: "^([01][0-9]|2[0-3]):[0-5][0-9](:[0-5][0-9])?$",
            },
            is_available: { type: "boolean" },
          },
        },
        BookingItemRequest: {
          type: "object",
          required: ["service_id"],
          properties: {
            service_id: { type: "string", format: "uuid" },
            quantity: { type: "integer", minimum: 1, maximum: 10, default: 1 },
          },
        },
        CreateBookingRequest: {
          type: "object",
          required: ["barber_id", "start_at", "items"],
          properties: {
            barber_id: { type: "string", format: "uuid" },
            start_at: {
              type: "string",
              format: "date-time",
              description:
                "Timestamp ISO-8601 dengan zona waktu; waktu harus tepat pada menit.",
            },
            items: {
              type: "array",
              minItems: 1,
              maxItems: 10,
              items: { $ref: "#/components/schemas/BookingItemRequest" },
            },
            notes: { type: "string", maxLength: 1000, nullable: true },
            voucher_code: {
              type: "string",
              maxLength: 30,
              description:
                "Opsional; dinormalisasi dengan trim dan uppercase. Harga/diskon dihitung backend.",
            },
          },
        },
        VoucherDefinitionRequest: {
          type: "object",
          required: [
            "code",
            "discount_type",
            "discount_value",
            "usage_limit",
            "start_at",
            "end_at",
          ],
          properties: {
            code: { type: "string", minLength: 1, maxLength: 30 },
            description: { type: "string", nullable: true },
            discount_type: { type: "string", enum: ["percentage", "fixed"] },
            discount_value: {
              type: "number",
              exclusiveMinimum: 0,
              maximum: 9999999999.99,
              description:
                "Untuk percentage, nilainya maksimum 100; untuk fixed, nominal diskon.",
            },
            minimum_transaction: {
              type: "number",
              minimum: 0,
              maximum: 9999999999.99,
              default: 0,
            },
            max_discount: {
              type: "number",
              exclusiveMinimum: 0,
              maximum: 9999999999.99,
              nullable: true,
              description: "Hanya berlaku untuk voucher percentage.",
            },
            usage_limit: { type: "integer", minimum: 1, maximum: 2147483647 },
            start_at: { type: "string", format: "date-time" },
            end_at: { type: "string", format: "date-time" },
            is_active: { type: "boolean", default: true },
          },
        },
        VoucherUpdateRequest: {
          type: "object",
          minProperties: 1,
          properties: {
            code: { type: "string", minLength: 1, maxLength: 30 },
            description: { type: "string", nullable: true },
            discount_type: { type: "string", enum: ["percentage", "fixed"] },
            discount_value: {
              type: "number",
              exclusiveMinimum: 0,
              maximum: 9999999999.99,
            },
            minimum_transaction: {
              type: "number",
              minimum: 0,
              maximum: 9999999999.99,
            },
            max_discount: {
              type: "number",
              exclusiveMinimum: 0,
              maximum: 9999999999.99,
              nullable: true,
            },
            usage_limit: { type: "integer", minimum: 1, maximum: 2147483647 },
            start_at: { type: "string", format: "date-time" },
            end_at: { type: "string", format: "date-time" },
            is_active: { type: "boolean" },
          },
        },
        ValidateVoucherRequest: {
          type: "object",
          required: ["code", "items"],
          properties: {
            code: { type: "string", minLength: 1, maxLength: 30 },
            items: {
              type: "array",
              minItems: 1,
              maxItems: 10,
              items: { $ref: "#/components/schemas/BookingItemRequest" },
            },
          },
        },
        BookingStatusRequest: {
          type: "object",
          required: ["status"],
          properties: {
            status: {
              type: "string",
              enum: [
                "pending",
                "confirmed",
                "in_progress",
                "completed",
                "cancelled",
              ],
            },
            CreateReviewRequest: {
              type: "object",
              required: ["booking_id", "rating"],
              additionalProperties: false,
              properties: {
                booking_id: { type: "string", format: "uuid" },
                rating: { type: "integer", minimum: 1, maximum: 5 },
                comment: {
                  type: "string",
                  maxLength: 1000,
                  nullable: true,
                },
              },
            },
            ReviewResponse: {
              type: "object",
              properties: {
                id: { type: "string", format: "uuid" },
                booking_id: { type: "string", format: "uuid" },
                customer_id: { type: "string", format: "uuid" },
                barber_id: { type: "string", format: "uuid" },
                rating: { type: "integer", minimum: 1, maximum: 5 },
                comment: { type: "string", nullable: true },
                created_at: { type: "string", format: "date-time" },
                customer_name: { type: "string" },
                barber_name: { type: "string" },
              },
            },
            LoyaltyRedeemRequest: {
              type: "object",
              required: ["points"],
              additionalProperties: false,
              properties: {
                points: {
                  type: "integer",
                  minimum: 1,
                  maximum: 2147483647,
                  description: "Jumlah poin positif yang akan ditukar.",
                },
              },
            },
            LoyaltyTransaction: {
              type: "object",
              properties: {
                id: { type: "string", format: "uuid" },
                booking_id: { type: "string", format: "uuid", nullable: true },
                transaction_type: {
                  type: "string",
                  enum: ["earn", "redeem", "adjustment"],
                },
                points: {
                  type: "integer",
                  description: "Earn bernilai positif; redeem bernilai negatif.",
                },
                description: { type: "string", nullable: true },
                created_at: { type: "string", format: "date-time" },
              },
            },
          },
        },
        QueueStatus: {
          type: "string",
          enum: ["waiting", "called", "serving", "completed", "cancelled"],
        },
        QueueCheckInRequest: {
          type: "object",
          required: ["qr_token"],
          properties: {
            qr_token: {
              type: "string",
              format: "uuid",
              description: "Token QR milik antrean customer.",
            },
          },
          WalkInQueueRequest: {
            type: "object",
            required: ["customer_name", "service_id"],
            additionalProperties: false,
            properties: {
              customer_name: { type: "string", minLength: 1, maxLength: 100 },
              phone_number: { type: "string", maxLength: 20 },
              service_id: { type: "string", format: "uuid" },
              barber_id: {
                type: "string",
                format: "uuid",
                description: "Kosongkan untuk memilih barber otomatis.",
              },
            },
          },
        },
        QueueResponse: {
          type: "object",
          properties: {
            id: { type: "string", format: "uuid" },
            booking_id: { type: "string", format: "uuid" },
            barber_id: { type: "string", format: "uuid" },
            customer_id: { type: "string", format: "uuid", nullable: true },
            source: { type: "string", enum: ["online", "walk_in"] },
            queue_date: { type: "string", format: "date" },
            queue_number: { type: "integer", minimum: 1 },
            status: { $ref: "#/components/schemas/QueueStatus" },
            estimated_start_at: { type: "string", format: "date-time", nullable: true },
            estimated_end_at: { type: "string", format: "date-time", nullable: true },
            checked_in_at: { type: "string", format: "date-time", nullable: true },
            started_at: { type: "string", format: "date-time", nullable: true },
            completed_at: { type: "string", format: "date-time", nullable: true },
            cancelled_at: { type: "string", format: "date-time", nullable: true },
            booking_status: {
              type: "string",
              enum: [
                "pending",
                "confirmed",
                "in_progress",
                "awaiting_payment",
                "completed",
                "cancelled",
                "no_show",
              ],
            },
            customer_name: { type: "string" },
            barber_name: { type: "string" },
          },
        },
      },
    },
    paths: {
      "/": {
        get: {
          tags: ["Health"],
          summary: "Status singkat API",
          responses: { 200: response("API berjalan.") },
        },
      },
      "/api/health": {
        get: {
          tags: ["Health"],
          summary: "Periksa koneksi API dan PostgreSQL",
          responses: {
            200: response("API dan database terhubung."),
            503: response("Database tidak tersedia."),
          },
        },
      },
      "/api/auth/register": {
        post: {
          tags: ["Authentication"],
          summary: "Daftarkan akun customer",
          requestBody: jsonRequestBody({
            $ref: "#/components/schemas/RegisterRequest",
          }),
          responses: {
            201: response("Registrasi berhasil."),
            400: response("Input tidak valid."),
            409: response("Email atau nomor telepon sudah digunakan."),
          },
        },
      },
      "/api/auth/login": {
        post: {
          tags: ["Authentication"],
          summary: "Login dan dapatkan JWT",
          requestBody: jsonRequestBody({
            $ref: "#/components/schemas/LoginRequest",
          }),
          responses: {
            200: response("Login berhasil."),
            400: response("Input tidak valid."),
            401: response("Kredensial tidak valid."),
          },
        },
      },
      "/api/auth/me": {
        get: {
          tags: ["Authentication"],
          summary: "Ambil profil pengguna aktif",
          security: [{ bearerAuth: [] }],
          responses: {
            200: response("Profil berhasil diambil."),
            401: response("JWT tidak valid atau tidak tersedia."),
          },
        },
      },
      "/api/services": {
        get: {
          tags: ["Services"],
          summary: "Daftar layanan aktif",
          responses: { 200: response("Daftar layanan.") },
        },
        post: {
          tags: ["Services"],
          summary: "Tambah layanan (admin)",
          security: [{ bearerAuth: [] }],
          requestBody: jsonRequestBody({
            $ref: "#/components/schemas/ServiceRequest",
          }),
          responses: {
            201: response("Layanan berhasil ditambahkan."),
            400: response("Input tidak valid."),
            401: response("JWT tidak valid atau tidak tersedia."),
            403: response("Hanya admin yang dapat mengelola layanan."),
          },
        },
      },
      "/api/hairstyles": {
        get: {
          tags: ["Hairstyles"],
          summary: "Daftar gaya rambut untuk Customer atau Admin",
          description:
            "Customer hanya menerima gaya aktif; Admin menerima semua gaya termasuk yang nonaktif.",
          security: [{ bearerAuth: [] }],
          responses: {
            200: response("Daftar gaya rambut."),
            401: response("JWT tidak valid atau tidak tersedia."),
            403: response("Role tidak dapat mengakses katalog gaya rambut."),
          },
        },
        post: {
          tags: ["Hairstyles"],
          summary: "Tambah gaya rambut (Admin)",
          security: [{ bearerAuth: [] }],
          requestBody: jsonRequestBody({
            $ref: "#/components/schemas/HairstyleWriteRequest",
          }),
          responses: {
            201: response("Gaya rambut berhasil ditambahkan."),
            400: response("Data gaya rambut tidak valid."),
            401: response("JWT tidak valid atau tidak tersedia."),
            403: response("Hanya Admin yang dapat mengelola katalog."),
          },
        },
      },
      "/api/hairstyles/{id}": {
        parameters: [
          {
            name: "id",
            in: "path",
            required: true,
            schema: { type: "string", format: "uuid" },
          },
        ],
        put: {
          tags: ["Hairstyles"],
          summary: "Ubah gaya rambut (Admin)",
          security: [{ bearerAuth: [] }],
          requestBody: jsonRequestBody({
            $ref: "#/components/schemas/HairstyleUpdateRequest",
          }),
          responses: {
            200: response("Gaya rambut berhasil diperbarui."),
            400: response("ID atau data gaya rambut tidak valid."),
            401: response("JWT tidak valid atau tidak tersedia."),
            403: response("Hanya Admin yang dapat mengelola katalog."),
            404: response("Gaya rambut tidak ditemukan."),
          },
        },
        delete: {
          tags: ["Hairstyles"],
          summary: "Hapus gaya rambut dari katalog (soft delete, Admin)",
          security: [{ bearerAuth: [] }],
          responses: {
            200: response("Gaya rambut dinonaktifkan dari katalog."),
            400: response("ID gaya rambut tidak valid."),
            401: response("JWT tidak valid atau tidak tersedia."),
            403: response("Hanya Admin yang dapat mengelola katalog."),
            404: response("Gaya rambut tidak ditemukan atau sudah nonaktif."),
          },
        },
      },
      "/api/hairstyles/recommendations": {
        get: {
          tags: ["Hairstyles"],
          summary: "Rekomendasi hairstyle untuk customer",
          description:
            "Mencocokkan pilihan customer dengan hairstyle aktif. Nilai database `all` menjadi fallback; kecocokan spesifik ditampilkan lebih dahulu. Jika tidak ada hasil, data berupa array kosong.",
          security: [{ bearerAuth: [] }],
          parameters: [
            {
              name: "face_shape",
              in: "query",
              required: true,
              schema: {
                type: "string",
                enum: ["oval", "round", "square", "heart", "oblong", "diamond"],
              },
            },
            {
              name: "hair_type",
              in: "query",
              required: true,
              schema: {
                type: "string",
                enum: ["straight", "wavy", "curly", "coily"],
              },
            },
          ],
          responses: {
            200: {
              description:
                "Daftar rekomendasi; dapat berupa array kosong jika tidak ada kecocokan.",
              content: {
                "application/json": {
                  schema: {
                    $ref: "#/components/schemas/HairstyleRecommendationResponse",
                  },
                },
              },
            },
            400: response("Parameter bentuk wajah atau jenis rambut tidak valid."),
            401: response("JWT tidak valid atau tidak tersedia."),
            403: response("Hanya customer yang dapat mengakses rekomendasi."),
          },
        },
      },
      "/api/services/{id}": {
        parameters: [
          {
            name: "id",
            in: "path",
            required: true,
            schema: { type: "string", format: "uuid" },
          },
        ],
        get: {
          tags: ["Services"],
          summary: "Detail layanan aktif",
          responses: {
            200: response("Detail layanan."),
            404: response("Layanan tidak ditemukan."),
          },
        },
        put: {
          tags: ["Services"],
          summary: "Ubah layanan (admin)",
          security: [{ bearerAuth: [] }],
          requestBody: jsonRequestBody({
            $ref: "#/components/schemas/ServiceRequest",
          }),
          responses: {
            200: response("Layanan berhasil diperbarui."),
            400: response("Input tidak valid."),
            401: response("JWT tidak valid atau tidak tersedia."),
            403: response("Hanya admin yang dapat mengelola layanan."),
            404: response("Layanan tidak ditemukan."),
          },
        },
        delete: {
          tags: ["Services"],
          summary: "Nonaktifkan layanan (admin)",
          security: [{ bearerAuth: [] }],
          responses: {
            200: response("Layanan berhasil dinonaktifkan."),
            401: response("JWT tidak valid atau tidak tersedia."),
            403: response("Hanya admin yang dapat mengelola layanan."),
            404: response("Layanan tidak ditemukan."),
          },
        },
      },
      "/api/barbers": {
        get: {
          tags: ["Barbers"],
          summary: "Daftar profil barber aktif",
          parameters: [
            {
              name: "is_available",
              in: "query",
              required: false,
              schema: { type: "boolean" },
            },
            {
              name: "date",
              in: "query",
              required: false,
              description:
                "Tanggal bisnis Asia/Jakarta (YYYY-MM-DD); barber yang cuti pada tanggal tersebut tidak ditampilkan.",
              schema: { type: "string", format: "date" },
            },
            {
              name: "service_ids",
              in: "query",
              required: false,
              description:
                "Comma-separated UUIDs; only barbers assigned to every requested active service are returned.",
              schema: { type: "string" },
            },
          ],
          responses: { 200: response("Daftar barber.") },
        },
        post: {
          tags: ["Barbers"],
          summary: "Buat akun dan profil barber (admin)",
          security: [{ bearerAuth: [] }],
          requestBody: jsonRequestBody({
            $ref: "#/components/schemas/BarberRequest",
          }),
          responses: {
            201: response("Barber berhasil ditambahkan."),
            400: response("Input tidak valid."),
            401: response("JWT tidak valid atau tidak tersedia."),
            403: response("Hanya admin yang dapat mengelola barber."),
            409: response("Email atau nomor telepon sudah digunakan."),
          },
        },
      },
      "/api/barbers/status": {
        get: {
          tags: ["Barbers"],
          summary: "Status terkini barber untuk dashboard customer",
          description:
            "Mengembalikan status dan jadwal barber hari ini tanpa data pelanggan. Estimasi selesai bersifat perkiraan dan dapat berubah.",
          security: [{ bearerAuth: [] }],
          responses: {
            200: response("Status barber dan estimasi layanan yang aman untuk customer."),
            401: response("JWT tidak valid atau tidak tersedia."),
            403: response("Endpoint hanya tersedia untuk customer."),
            500: response("Status barber tidak dapat diambil."),
          },
        },
      },
      "/api/barbers/admin": {
        get: {
          tags: ["Barbers"],
          summary: "Daftar semua barber termasuk akun nonaktif (admin)",
          security: [{ bearerAuth: [] }],
          responses: {
            200: response("Daftar barber untuk pengelolaan admin."),
            401: response("JWT tidak valid atau tidak tersedia."),
            403: response("Hanya admin yang dapat melihat daftar ini."),
          },
        },
      },
      "/api/barbers/{barberId}/services": {
        parameters: [
          {
            name: "barberId",
            in: "path",
            required: true,
            schema: { type: "string", format: "uuid" },
          },
        ],
        get: {
          tags: ["Barbers"],
          summary: "Daftar layanan aktif yang dapat dikerjakan barber",
          security: [{ bearerAuth: [] }],
          responses: {
            200: response("Admin melihat semua relasi; customer hanya layanan aktif."),
            401: response("JWT tidak valid atau tidak tersedia."),
            403: response("Akses hanya untuk admin atau customer."),
            404: response("Barber tidak ditemukan."),
          },
        },
        post: {
          tags: ["Barbers"],
          summary: "Tambahkan layanan ke barber (admin)",
          security: [{ bearerAuth: [] }],
          requestBody: jsonRequestBody({
            type: "object",
            required: ["service_id"],
            properties: {
              service_id: { type: "string", format: "uuid" },
            },
          }),
          responses: {
            200: response("Layanan ditambahkan ke barber."),
            400: response("ID barber atau layanan tidak valid."),
            401: response("JWT tidak valid atau tidak tersedia."),
            403: response("Hanya admin yang dapat mengelola layanan barber."),
            404: response("Barber atau layanan aktif tidak ditemukan."),
          },
        },
      },
      "/api/barbers/{barberId}/services/{serviceId}": {
        parameters: [
          {
            name: "barberId",
            in: "path",
            required: true,
            schema: { type: "string", format: "uuid" },
          },
          {
            name: "serviceId",
            in: "path",
            required: true,
            schema: { type: "string", format: "uuid" },
          },
        ],
        delete: {
          tags: ["Barbers"],
          summary: "Hapus relasi layanan dari barber (admin)",
          security: [{ bearerAuth: [] }],
          responses: {
            200: response("Layanan dihapus dari barber."),
            400: response("ID barber atau layanan tidak valid."),
            401: response("JWT tidak valid atau tidak tersedia."),
            403: response("Hanya admin yang dapat mengelola layanan barber."),
            404: response("Relasi barber-layanan tidak ditemukan."),
          },
        },
      },
      "/api/barbers/{id}": {
        parameters: [
          {
            name: "id",
            in: "path",
            required: true,
            schema: { type: "string", format: "uuid" },
          },
        ],
        get: {
          tags: ["Barbers"],
          summary: "Detail barber aktif dan portofolionya",
          responses: {
            200: response("Detail barber."),
            404: response("Barber tidak ditemukan."),
          },
        },
        put: {
          tags: ["Barbers"],
          summary: "Perbarui akun atau profil barber (admin)",
          security: [{ bearerAuth: [] }],
          requestBody: jsonRequestBody({
            $ref: "#/components/schemas/BarberUpdateRequest",
          }),
          responses: {
            200: response("Barber berhasil diperbarui."),
            400: response("ID atau input tidak valid."),
            401: response("JWT tidak valid atau tidak tersedia."),
            403: response("Hanya admin yang dapat mengelola barber."),
            404: response("Barber tidak ditemukan."),
            409: response("Email atau nomor telepon sudah digunakan."),
          },
        },
        delete: {
          tags: ["Barbers"],
          summary: "Nonaktifkan akun barber tanpa menghapus riwayat (admin)",
          security: [{ bearerAuth: [] }],
          responses: {
            200: response("Barber berhasil dinonaktifkan."),
            400: response("ID tidak valid."),
            401: response("JWT tidak valid atau tidak tersedia."),
            403: response("Hanya admin yang dapat mengelola barber."),
            404: response("Barber tidak ditemukan."),
          },
        },
      },
      "/api/barbers/{barberId}/portfolios": {
        parameters: [
          {
            name: "barberId",
            in: "path",
            required: true,
            schema: { type: "string", format: "uuid" },
          },
        ],
        get: {
          tags: ["Portfolios"],
          summary: "Daftar portfolio publik milik barber",
          responses: {
            200: response("Daftar portfolio barber."),
            400: response("ID barber tidak valid."),
            404: response("Barber tidak ditemukan."),
          },
        },
      },
      "/api/barbers/{barberId}/portfolios/{portfolioId}": {
        parameters: [
          {
            name: "barberId",
            in: "path",
            required: true,
            schema: { type: "string", format: "uuid" },
          },
          {
            name: "portfolioId",
            in: "path",
            required: true,
            schema: { type: "string", format: "uuid" },
          },
        ],
        get: {
          tags: ["Portfolios"],
          summary: "Detail portfolio publik milik barber",
          responses: {
            200: response("Detail portfolio barber."),
            400: response("ID barber atau portfolio tidak valid."),
            404: response("Portfolio tidak ditemukan."),
          },
        },
      },
      "/api/portfolios": {
        post: {
          tags: ["Portfolios"],
          summary: "Buat portfolio untuk barber yang sedang login",
          security: [{ bearerAuth: [] }],
          requestBody: jsonRequestBody({
            $ref: "#/components/schemas/PortfolioWriteRequest",
          }),
          responses: {
            201: response("Portfolio berhasil dibuat."),
            400: response("Data portfolio tidak valid."),
            401: response("JWT tidak valid atau tidak tersedia."),
            403: response("Hanya barber yang dapat mengelola portfolio."),
            404: response("Profil barber tidak ditemukan."),
          },
        },
      },
      "/api/portfolios/{id}": {
        parameters: [
          {
            name: "id",
            in: "path",
            required: true,
            schema: { type: "string", format: "uuid" },
          },
        ],
        put: {
          tags: ["Portfolios"],
          summary: "Perbarui portfolio milik barber yang sedang login",
          security: [{ bearerAuth: [] }],
          requestBody: jsonRequestBody({
            $ref: "#/components/schemas/PortfolioWriteRequest",
          }),
          responses: {
            200: response("Portfolio berhasil diperbarui."),
            400: response("ID atau data portfolio tidak valid."),
            401: response("JWT tidak valid atau tidak tersedia."),
            403: response("Hanya barber yang dapat mengelola portfolio."),
            404: response("Portfolio tidak ditemukan."),
          },
        },
        delete: {
          tags: ["Portfolios"],
          summary: "Hapus portfolio milik barber yang sedang login",
          security: [{ bearerAuth: [] }],
          responses: {
            200: response("Portfolio berhasil dihapus."),
            400: response("ID portfolio tidak valid."),
            401: response("JWT tidak valid atau tidak tersedia."),
            403: response("Hanya barber yang dapat mengelola portfolio."),
            404: response("Portfolio tidak ditemukan."),
          },
        },
      },
      "/api/notifications": {
        get: {
          tags: ["Notifications"],
          summary: "Daftar notifikasi milik pengguna yang login",
          description:
            "Customer, barber, dan admin hanya melihat notifikasi milik sendiri. Parameter query selain limit dan offset ditolak.",
          security: [{ bearerAuth: [] }],
          parameters: [
            {
              name: "limit",
              in: "query",
              required: false,
              description: "Jumlah maksimal notifikasi per halaman.",
              schema: {
                type: "integer",
                minimum: 1,
                maximum: 100,
                default: 50,
              },
            },
            {
              name: "offset",
              in: "query",
              required: false,
              description: "Jumlah notifikasi yang dilewati.",
              schema: {
                type: "integer",
                minimum: 0,
                maximum: 1_000_000,
                default: 0,
              },
            },
          ],
          responses: {
            200: {
              description: "Daftar notifikasi dan informasi pagination.",
              content: {
                "application/json": {
                  schema: {
                    $ref: "#/components/schemas/NotificationListResponse",
                  },
                },
              },
            },
            400: response("Parameter query tidak valid."),
            401: response("JWT tidak valid atau tidak tersedia."),
            403: response("Role pengguna tidak didukung."),
            500: response("Gagal mengambil daftar notifikasi."),
          },
        },
      },
      "/api/notifications/{id}/read": {
        parameters: [
          {
            name: "id",
            in: "path",
            required: true,
            schema: { type: "string", format: "uuid" },
          },
        ],
        patch: {
          tags: ["Notifications"],
          summary: "Tandai notifikasi milik pengguna sebagai telah dibaca",
          description:
            "Pengguna hanya dapat memperbarui notifikasi miliknya sendiri.",
          security: [{ bearerAuth: [] }],
          responses: {
            200: {
              description: "Notifikasi berhasil ditandai telah dibaca.",
              content: {
                "application/json": {
                  schema: {
                    $ref: "#/components/schemas/NotificationResponse",
                  },
                },
              },
            },
            400: response("ID notifikasi tidak valid."),
            401: response("JWT tidak valid atau tidak tersedia."),
            403: response("Role pengguna tidak didukung."),
            404: response("Notifikasi tidak ditemukan atau bukan milik pengguna."),
            500: response("Gagal memperbarui notifikasi."),
          },
        },
      },
      "/api/barbers/{barberId}/schedules": {
        parameters: [
          {
            name: "barberId",
            in: "path",
            required: true,
            schema: { type: "string", format: "uuid" },
          },
        ],
        get: {
          tags: ["Barbers"],
          summary: "Lihat jadwal barber",
          responses: {
            200: response("Jadwal barber berhasil diambil."),
            404: response("Barber tidak ditemukan atau tidak aktif."),
          },
        },
        post: {
          tags: ["Barbers"],
          summary: "Tambah jadwal barber (admin)",
          security: [{ bearerAuth: [] }],
          requestBody: jsonRequestBody({
            $ref: "#/components/schemas/ScheduleRequest",
          }),
          responses: {
            201: response("Jadwal barber berhasil ditambahkan."),
            400: response("ID atau data jadwal tidak valid."),
            401: response("JWT tidak valid atau tidak tersedia."),
            403: response("Hanya admin yang dapat mengelola jadwal."),
            404: response("Barber tidak ditemukan."),
            409: response("Barber tidak tersedia atau jadwal bertabrakan."),
          },
        },
      },
      "/api/barbers/{barberId}/schedules/{scheduleId}": {
        parameters: [
          {
            name: "barberId",
            in: "path",
            required: true,
            schema: { type: "string", format: "uuid" },
          },
          {
            name: "scheduleId",
            in: "path",
            required: true,
            schema: { type: "string", format: "uuid" },
          },
        ],
        patch: {
          tags: ["Barbers"],
          summary: "Ubah sebagian data jadwal barber (admin)",
          security: [{ bearerAuth: [] }],
          requestBody: jsonRequestBody({
            $ref: "#/components/schemas/ScheduleUpdateRequest",
          }),
          responses: {
            200: response("Jadwal barber berhasil diperbarui."),
            400: response("ID atau data jadwal tidak valid."),
            401: response("JWT tidak valid atau tidak tersedia."),
            403: response("Hanya admin yang dapat mengelola jadwal."),
            404: response("Barber atau jadwal tidak ditemukan."),
            409: response("Barber tidak tersedia atau jadwal bertabrakan."),
          },
        },
        delete: {
          tags: ["Barbers"],
          summary: "Hapus jadwal barber (admin)",
          security: [{ bearerAuth: [] }],
          responses: {
            200: response("Jadwal barber berhasil dihapus."),
            400: response("ID barber atau jadwal tidak valid."),
            401: response("JWT tidak valid atau tidak tersedia."),
            403: response("Hanya admin yang dapat mengelola jadwal."),
            404: response("Barber atau jadwal tidak ditemukan."),
          },
        },
      },
      "/api/barbers/{barberId}/time-off": {
        parameters: [
          {
            name: "barberId",
            in: "path",
            required: true,
            schema: { type: "string", format: "uuid" },
          },
        ],
        post: {
          tags: ["Barbers"],
          summary: "Tetapkan cuti barber pada tanggal tertentu (admin)",
          security: [{ bearerAuth: [] }],
          requestBody: jsonRequestBody({
            type: "object",
            required: ["leave_date"],
            additionalProperties: false,
            properties: {
              leave_date: { type: "string", format: "date" },
            },
          }),
          responses: {
            201: response("Cuti barber berhasil ditetapkan."),
            400: response("ID barber atau tanggal cuti tidak valid."),
            401: response("JWT tidak valid atau tidak tersedia."),
            403: response("Hanya admin yang dapat mengelola cuti barber."),
            404: response("Barber tidak ditemukan."),
            409: response(
              "Tanggal sudah ditetapkan sebagai cuti atau memiliki reservasi aktif."
            ),
          },
        },
      },
      "/api/barbers/{barberId}/time-off/{leaveDate}": {
        parameters: [
          {
            name: "barberId",
            in: "path",
            required: true,
            schema: { type: "string", format: "uuid" },
          },
          {
            name: "leaveDate",
            in: "path",
            required: true,
            schema: { type: "string", format: "date" },
          },
        ],
        delete: {
          tags: ["Barbers"],
          summary: "Batalkan cuti barber pada tanggal tertentu (admin)",
          security: [{ bearerAuth: [] }],
          responses: {
            200: response("Cuti barber berhasil dibatalkan."),
            400: response("ID barber atau tanggal cuti tidak valid."),
            401: response("JWT tidak valid atau tidak tersedia."),
            403: response("Hanya admin yang dapat mengelola cuti barber."),
            404: response("Tanggal cuti barber tidak ditemukan."),
          },
        },
      },
      "/api/bookings": {
        get: {
          tags: ["Bookings"],
          summary: "Daftar reservasi sesuai role pengguna",
          description:
            "Customer hanya melihat miliknya, barber hanya reservasi yang ditugaskan kepadanya, admin melihat semua.",
          security: [{ bearerAuth: [] }],
          parameters: [
            {
              name: "status",
              in: "query",
              required: false,
              schema: {
                type: "string",
                enum: [
                  "pending",
                  "confirmed",
                  "in_progress",
                  "awaiting_payment",
                  "completed",
                  "cancelled",
                  "no_show",
                ],
              },
            },
          ],
          responses: {
            200: response("Daftar reservasi."),
            400: response("Filter tidak valid."),
            401: response("JWT tidak valid atau tidak tersedia."),
          },
        },
        post: {
          tags: ["Bookings"],
          summary: "Buat reservasi customer",
          description:
            "Harga dan durasi dihitung dari layanan aktif di database. Voucher opsional diterapkan dan kuotanya dikonsumsi dalam transaksi yang sama. Pembuatan reservasi tidak membuat antrean.",
          security: [{ bearerAuth: [] }],
          requestBody: jsonRequestBody({
            $ref: "#/components/schemas/CreateBookingRequest",
          }),
          responses: {
            201: response("Reservasi berhasil dibuat."),
            400: response("Input tidak valid atau waktu bukan di masa depan."),
            401: response("JWT tidak valid atau tidak tersedia."),
            403: response("Hanya customer aktif yang dapat membuat reservasi."),
            404: response("Barber tidak ditemukan."),
            409: response(
              "Barber cuti, layanan tidak aktif, di luar jadwal, atau waktu terisi."
            ),
          },
        },
      },
      "/api/bookings/{id}": {
        parameters: [
          {
            name: "id",
            in: "path",
            required: true,
            schema: { type: "string", format: "uuid" },
          },
        ],
        get: {
          tags: ["Bookings"],
          summary: "Detail reservasi dan snapshot layanan",
          security: [{ bearerAuth: [] }],
          responses: {
            200: response("Detail reservasi."),
            401: response("JWT tidak valid atau tidak tersedia."),
            404: response("Reservasi tidak ditemukan atau tidak dapat diakses."),
          },
        },
      },
      "/api/bookings/{id}/cancel": {
        parameters: [
          {
            name: "id",
            in: "path",
            required: true,
            schema: { type: "string", format: "uuid" },
          },
        ],
        patch: {
          tags: ["Bookings"],
          summary: "Batalkan reservasi milik customer",
          description:
            "Hanya reservasi pending atau confirmed yang belum dimulai yang dapat dibatalkan. Jika memakai voucher, kuota dikembalikan tepat satu kali.",
          security: [{ bearerAuth: [] }],
          responses: {
            200: response("Reservasi berhasil dibatalkan."),
            401: response("JWT tidak valid atau tidak tersedia."),
            403: response("Hanya customer yang dapat membatalkan reservasi."),
            404: response("Reservasi tidak ditemukan."),
            409: response("Status tidak dapat dibatalkan atau reservasi telah dimulai."),
          },
        },
      },
      "/api/bookings/{id}/status": {
        parameters: [
          {
            name: "id",
            in: "path",
            required: true,
            schema: { type: "string", format: "uuid" },
          },
        ],
        patch: {
          tags: ["Bookings"],
          summary: "Ubah status reservasi (barber yang ditugaskan atau admin)",
          description:
            "Transisi dibatasi: pending ke confirmed/cancelled; confirmed ke in_progress/cancelled; in_progress ke completed oleh admin. Menyelesaikan layanan mengubah booking ke awaiting_payment dan membuat pembayaran tunai pending; booking baru completed setelah pembayaran tunai dikonfirmasi. Booking confirmed tanpa check-in otomatis menjadi no_show setelah toleransi 10 menit.",
          security: [{ bearerAuth: [] }],
          requestBody: jsonRequestBody({
            $ref: "#/components/schemas/BookingStatusRequest",
          }),
          responses: {
            200: response("Status reservasi berhasil diperbarui."),
            400: response("ID atau status tidak valid."),
            401: response("JWT tidak valid atau tidak tersedia."),
            403: response("Role tidak dapat mengubah status reservasi."),
            404: response("Reservasi tidak ditemukan atau bukan milik barber."),
            409: response("Transisi status tidak diizinkan."),
          },
        },
      },
      "/api/bookings/{id}/check-in": {
        parameters: [
          {
            name: "id",
            in: "path",
            required: true,
            schema: { type: "string", format: "uuid" },
          },
        ],
        patch: {
          tags: ["Bookings"],
          summary: "Check-in manual oleh admin",
          description:
            "Mencatat check-in reservasi confirmed hingga 10 menit setelah waktu mulai (check-in lebih awal diperbolehkan). Check-in QR customer tetap tersedia.",
          security: [{ bearerAuth: [] }],
          responses: {
            200: response("Check-in manual berhasil."),
            401: response("JWT tidak valid atau tidak tersedia."),
            403: response("Hanya admin yang dapat melakukan check-in manual."),
            404: response("Antrean reservasi tidak ditemukan."),
            409: response("Reservasi tidak aktif atau batas check-in telah lewat."),
          },
        },
      },
      "/api/bookings/{id}/payments/cash/confirm": {
        parameters: [
          {
            name: "id",
            in: "path",
            required: true,
            schema: { type: "string", format: "uuid" },
          },
        ],
        patch: {
          tags: ["Payments"],
          summary: "Konfirmasi pembayaran tunai oleh admin",
          description:
            "Hanya pembayaran cash pending yang dapat dikonfirmasi. Nominal diambil dari total booking, lalu status booking menjadi completed secara atomik. Tidak tersedia konfirmasi digital tanpa verifikasi payment gateway.",
          security: [{ bearerAuth: [] }],
          responses: {
            200: response("Pembayaran tunai dan booking berhasil diselesaikan."),
            401: response("JWT tidak valid atau tidak tersedia."),
            403: response("Hanya admin yang dapat mengonfirmasi pembayaran tunai."),
            404: response("Reservasi tidak ditemukan."),
            409: response("Pembayaran tidak pending atau sudah diproses."),
          },
        },
      },
      "/api/vouchers": {
        get: {
          tags: ["Vouchers"],
          summary: "Daftar voucher (admin)",
          security: [{ bearerAuth: [] }],
          responses: {
            200: response("Daftar voucher."),
            401: response("JWT tidak valid atau tidak tersedia."),
            403: response("Hanya admin yang dapat mengelola voucher."),
          },
        },
        post: {
          tags: ["Vouchers"],
          summary: "Buat voucher (admin)",
          description:
            "Kode dinormalisasi dengan trim dan uppercase. Batas penggunaan global wajib ditentukan.",
          security: [{ bearerAuth: [] }],
          requestBody: jsonRequestBody({
            $ref: "#/components/schemas/VoucherDefinitionRequest",
          }),
          responses: {
            201: response("Voucher berhasil dibuat."),
            400: response("Data voucher tidak valid."),
            401: response("JWT tidak valid atau tidak tersedia."),
            403: response("Hanya admin yang dapat mengelola voucher."),
            409: response("Kode voucher sudah digunakan."),
          },
        },
      },
      "/api/vouchers/validate": {
        post: {
          tags: ["Vouchers"],
          summary: "Validasi voucher untuk daftar layanan customer",
          description:
            "Backend mengambil harga layanan dari database. Validasi ini tidak memesan kuota; voucher divalidasi ulang saat booking dibuat.",
          security: [{ bearerAuth: [] }],
          requestBody: jsonRequestBody({
            $ref: "#/components/schemas/ValidateVoucherRequest",
          }),
          responses: {
            200: response("Voucher valid beserta nilai diskon dan total."),
            400: response("Data validasi tidak valid."),
            401: response("JWT tidak valid atau tidak tersedia."),
            403: response("Hanya customer yang dapat memvalidasi voucher."),
            404: response("Voucher tidak ditemukan."),
            409: response("Voucher tidak berlaku untuk transaksi ini."),
          },
        },
      },
      "/api/vouchers/{id}": {
        parameters: [
          {
            name: "id",
            in: "path",
            required: true,
            schema: { type: "string", format: "uuid" },
          },
        ],
        get: {
          tags: ["Vouchers"],
          summary: "Detail voucher (admin)",
          security: [{ bearerAuth: [] }],
          responses: {
            200: response("Detail voucher."),
            401: response("JWT tidak valid atau tidak tersedia."),
            403: response("Hanya admin yang dapat mengelola voucher."),
            404: response("Voucher tidak ditemukan."),
          },
        },
        patch: {
          tags: ["Vouchers"],
          summary: "Ubah atau aktifkan/nonaktifkan voucher (admin)",
          description:
            "Kirim satu atau lebih perubahan. Batas kuota tidak dapat diturunkan di bawah jumlah penggunaan yang sudah tercatat.",
          security: [{ bearerAuth: [] }],
          requestBody: jsonRequestBody({
            $ref: "#/components/schemas/VoucherUpdateRequest",
          }),
          responses: {
            200: response("Voucher berhasil diperbarui."),
            400: response("Data perubahan tidak valid."),
            401: response("JWT tidak valid atau tidak tersedia."),
            403: response("Hanya admin yang dapat mengelola voucher."),
            404: response("Voucher tidak ditemukan."),
            409: response("Kode digunakan voucher lain atau batas kuota tidak valid."),
          },
        },
      },
      "/api/reviews": {
        post: {
          tags: ["Reviews"],
          summary: "Buat review untuk booking yang selesai",
          description:
            "Hanya customer pemilik booking completed yang dapat membuat satu review.",
          security: [{ bearerAuth: [] }],
          requestBody: jsonRequestBody({
            $ref: "#/components/schemas/CreateReviewRequest",
          }),
          responses: {
            201: response("Review berhasil dibuat."),
            400: response("Booking atau data review tidak valid."),
            401: response("JWT tidak valid atau tidak tersedia."),
            403: response("Hanya customer yang dapat membuat review."),
            404: response("Booking tidak ditemukan atau bukan milik customer."),
            409: response("Booking belum selesai atau sudah memiliki review."),
            500: response("Gagal membuat review."),
          },
        },
      },
      "/api/reviews/my": {
        get: {
          tags: ["Reviews"],
          summary: "Daftar review milik customer",
          security: [{ bearerAuth: [] }],
          responses: {
            200: response("Daftar review customer."),
            401: response("JWT tidak valid atau tidak tersedia."),
            403: response("Hanya customer yang dapat mengakses endpoint ini."),
            500: response("Gagal mengambil review customer."),
          },
        },
      },
      "/api/reviews/barber/{barberId}": {
        parameters: [
          {
            name: "barberId",
            in: "path",
            required: true,
            schema: { type: "string", format: "uuid" },
          },
        ],
        get: {
          tags: ["Reviews"],
          summary: "Daftar review dan rating agregat barber",
          responses: {
            200: response("Daftar review beserta rata-rata rating."),
            400: response("ID barber tidak valid."),
            404: response("Barber tidak ditemukan."),
            500: response("Gagal mengambil review barber."),
          },
        },
      },
      "/api/reviews/{id}": {
        parameters: [
          {
            name: "id",
            in: "path",
            required: true,
            schema: { type: "string", format: "uuid" },
          },
        ],
        get: {
          tags: ["Reviews"],
          summary: "Detail review",
          description:
            "Customer hanya melihat review miliknya, barber hanya review miliknya, dan admin dapat melihat seluruh review.",
          security: [{ bearerAuth: [] }],
          responses: {
            200: response("Detail review."),
            400: response("ID review tidak valid."),
            401: response("JWT tidak valid atau tidak tersedia."),
            404: response("Review tidak ditemukan atau tidak dapat diakses."),
            500: response("Gagal mengambil detail review."),
          },
        },
      },
      "/api/loyalty/balance": {
        get: {
          tags: ["Loyalty"],
          summary: "Lihat saldo poin customer yang login",
          description:
            "Saldo selalu dibatasi pada customer dari JWT; endpoint tidak menerima user_id.",
          security: [{ bearerAuth: [] }],
          responses: {
            200: response("Saldo poin customer."),
            401: response("JWT tidak valid atau tidak tersedia."),
            403: response("Hanya customer yang dapat mengakses endpoint ini."),
            500: response("Gagal mengambil saldo poin."),
          },
        },
      },
      "/api/loyalty/history": {
        get: {
          tags: ["Loyalty"],
          summary: "Lihat riwayat poin customer yang login",
          description:
            "Riwayat selalu dibatasi pada customer dari JWT. Pagination default limit 50, maksimum 100.",
          security: [{ bearerAuth: [] }],
          parameters: [
            {
              name: "limit",
              in: "query",
              schema: { type: "integer", minimum: 1, maximum: 100, default: 50 },
            },
            {
              name: "offset",
              in: "query",
              schema: { type: "integer", minimum: 0, default: 0 },
            },
          ],
          responses: {
            200: response("Riwayat transaksi poin customer."),
            400: response("Parameter riwayat tidak valid."),
            401: response("JWT tidak valid atau tidak tersedia."),
            403: response("Hanya customer yang dapat mengakses endpoint ini."),
            500: response("Gagal mengambil riwayat poin."),
          },
        },
      },
      "/api/loyalty/redeem": {
        post: {
          tags: ["Loyalty"],
          summary: "Tukar poin customer yang login",
          description:
            "Poin request harus positif. User ditentukan dari JWT; redeem disimpan sebagai transaksi poin negatif.",
          security: [{ bearerAuth: [] }],
          requestBody: jsonRequestBody({
            $ref: "#/components/schemas/LoyaltyRedeemRequest",
          }),
          responses: {
            201: response("Penukaran poin berhasil."),
            400: response("Jumlah poin tidak valid atau body memuat field tambahan."),
            401: response("JWT tidak valid atau tidak tersedia."),
            403: response("Hanya customer aktif yang dapat menukar poin."),
            409: response("Saldo poin tidak mencukupi."),
            500: response("Gagal menukar poin."),
          },
        },
      },
      "/api/queues/my": {
        get: {
          tags: ["Queues"],
          summary: "Daftar antrean milik customer",
          security: [{ bearerAuth: [] }],
          responses: {
            200: response("Daftar antrean customer."),
            401: response("JWT tidak valid atau tidak tersedia."),
            403: response("Hanya customer yang dapat mengakses endpoint ini."),
            500: response("Gagal mengambil daftar antrean."),
          },
        },
      },
      "/api/queues/walk-in": {
        post: {
          tags: ["Queues"],
          summary: "Mendaftarkan pelanggan walk-in ke antrean",
          description:
            "Hanya admin. Membuat booking dan antrean pada sistem yang sama; harga dan durasi diambil dari layanan aktif. Estimasi tidak menjamin waktu layanan.",
          security: [{ bearerAuth: [] }],
          requestBody: jsonRequestBody({
            $ref: "#/components/schemas/WalkInQueueRequest",
          }),
          responses: {
            201: response("Antrean walk-in berhasil dibuat."),
            400: response("Data walk-in tidak valid."),
            401: response("JWT tidak valid atau tidak tersedia."),
            403: response("Hanya admin yang dapat menambahkan antrean walk-in."),
            409: response("Barber atau layanan tidak tersedia."),
            500: response("Gagal membuat antrean walk-in."),
          },
        },
      },
      "/api/queues/check-in": {
        post: {
          tags: ["Queues"],
          summary: "Check-in antrean menggunakan QR token",
          description:
            "Token hanya dapat digunakan oleh customer pemilik booking dan hanya sekali.",
          security: [{ bearerAuth: [] }],
          requestBody: jsonRequestBody({
            $ref: "#/components/schemas/QueueCheckInRequest",
          }),
          responses: {
            200: response("Check-in berhasil."),
            400: response("QR token tidak valid."),
            401: response("JWT tidak valid atau tidak tersedia."),
            404: response("Antrean atau QR token tidak ditemukan."),
            409: response("Token sudah dipakai atau antrean tidak aktif."),
            500: response("Gagal melakukan check-in."),
          },
        },
      },
      "/api/queues/{id}": {
        parameters: [
          {
            name: "id",
            in: "path",
            required: true,
            schema: { type: "string", format: "uuid" },
          },
        ],
        get: {
          tags: ["Queues"],
          summary: "Detail antrean",
          description:
            "Customer hanya dapat melihat antreannya sendiri; barber hanya antrean miliknya; admin dapat melihat semua antrean.",
          security: [{ bearerAuth: [] }],
          responses: {
            200: response("Detail antrean beserta estimasi waktu."),
            400: response("ID antrean tidak valid."),
            401: response("JWT tidak valid atau tidak tersedia."),
            404: response("Antrean tidak ditemukan atau tidak dapat diakses."),
            500: response("Gagal mengambil detail antrean."),
          },
        },
      },
      "/api/queues/{id}/check-in": {
        parameters: [
          {
            name: "id",
            in: "path",
            required: true,
            schema: { type: "string", format: "uuid" },
          },
        ],
        patch: {
          tags: ["Queues"],
          summary: "Check-in antrean berdasarkan ID dan QR token",
          security: [{ bearerAuth: [] }],
          requestBody: jsonRequestBody({
            $ref: "#/components/schemas/QueueCheckInRequest",
          }),
          responses: {
            200: response("Check-in berhasil."),
            400: response("ID atau QR token tidak valid."),
            401: response("JWT tidak valid atau tidak tersedia."),
            404: response("Antrean tidak ditemukan."),
            409: response("Token sudah dipakai atau antrean tidak aktif."),
            500: response("Gagal melakukan check-in."),
          },
        },
      },
      "/api/barbers/{barberId}/queues/today": {
        parameters: [
          {
            name: "barberId",
            in: "path",
            required: true,
            schema: { type: "string", format: "uuid" },
          },
        ],
        get: {
          tags: ["Queues"],
          summary: "Antrean harian milik barber",
          description:
            "Barber hanya dapat melihat barber yang ditugaskan kepadanya; admin dapat melihat semua barber.",
          security: [{ bearerAuth: [] }],
          responses: {
            200: response("Daftar antrean harian."),
            400: response("ID barber tidak valid."),
            401: response("JWT tidak valid atau tidak tersedia."),
            403: response("Role tidak dapat mengakses endpoint ini."),
            404: response("Barber tidak ditemukan."),
            500: response("Gagal mengambil antrean harian."),
          },
        },
      },
      "/api/queues/{id}/call": {
        parameters: [
          {
            name: "id",
            in: "path",
            required: true,
            schema: { type: "string", format: "uuid" },
          },
        ],
        patch: {
          tags: ["Queues"],
          summary: "Memanggil customer",
          security: [{ bearerAuth: [] }],
          responses: {
            200: response("Status antrean berubah menjadi called."),
            400: response("ID antrean tidak valid."),
            401: response("JWT tidak valid atau tidak tersedia."),
            403: response("Hanya barber atau admin."),
            404: response("Antrean tidak ditemukan."),
            409: response("Transisi status tidak valid."),
            500: response("Gagal memanggil antrean."),
          },
        },
      },
      "/api/queues/{id}/start": {
        parameters: [
          {
            name: "id",
            in: "path",
            required: true,
            schema: { type: "string", format: "uuid" },
          },
        ],
        patch: {
          tags: ["Queues"],
          summary: "Memulai layanan antrean",
          description:
            "Memulai layanan akan menyinkronkan booking terkait menjadi in_progress.",
          security: [{ bearerAuth: [] }],
          responses: {
            200: response("Status antrean berubah menjadi serving."),
            400: response("ID antrean tidak valid."),
            401: response("JWT tidak valid atau tidak tersedia."),
            403: response("Hanya barber atau admin."),
            404: response("Antrean tidak ditemukan."),
            409: response("Transisi status tidak valid."),
            500: response("Gagal memulai layanan."),
          },
        },
      },
      "/api/queues/{id}/complete": {
        parameters: [
          {
            name: "id",
            in: "path",
            required: true,
            schema: { type: "string", format: "uuid" },
          },
        ],
        patch: {
          tags: ["Queues"],
          summary: "Menyelesaikan layanan antrean",
          description:
            "Admin menyelesaikan layanan secara manual. Antrean menjadi completed dan booking berpindah ke awaiting_payment; barber dapat melayani antrean berikutnya tanpa menunggu pembayaran.",
          security: [{ bearerAuth: [] }],
          responses: {
            200: response("Status antrean berubah menjadi completed."),
            400: response("ID antrean tidak valid."),
            401: response("JWT tidak valid atau tidak tersedia."),
            403: response("Hanya admin yang dapat menyelesaikan layanan."),
            404: response("Antrean tidak ditemukan."),
            409: response("Transisi status tidak valid."),
            500: response("Gagal menyelesaikan layanan."),
          },
        },
      },
      "/api/queues/{id}/cancel": {
        parameters: [
          {
            name: "id",
            in: "path",
            required: true,
            schema: { type: "string", format: "uuid" },
          },
        ],
        patch: {
          tags: ["Queues"],
          summary: "Membatalkan antrean",
          description:
            "Customer hanya dapat membatalkan antreannya sendiri. Layanan serving dapat dibatalkan admin, tetapi tidak oleh barber/customer.",
          security: [{ bearerAuth: [] }],
          responses: {
            200: response("Antrean berhasil dibatalkan."),
            400: response("ID antrean tidak valid."),
            401: response("JWT tidak valid atau tidak tersedia."),
            403: response("Role tidak dapat membatalkan antrean."),
            404: response("Antrean tidak ditemukan."),
            409: response("Status antrean tidak dapat dibatalkan."),
            500: response("Gagal membatalkan antrean."),
          },
        },
      },
    },
  },
  apis: [],
});

module.exports = swaggerSpec;
