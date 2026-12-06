const pool = require("../config/database");
const {
  hairstyleIdSchema,
  hairstyleRecommendationQuerySchema,
  hairstyleWriteSchema,
  updateHairstyleSchema,
} = require("../validators/hairstyleValidator");

const getHairstyles = async (req, res) => {
  try {
    const activeFilter =
      req.user.role === "admin" ? "" : "WHERE is_active = TRUE";
    const result = await pool.query(
      `SELECT id, hairstyle_name, description, image_url, face_shape,
              hair_type, is_active, created_at, updated_at
       FROM hairstyles
       ${activeFilter}
       ORDER BY hairstyle_name ASC, id ASC`
    );

    return res.status(200).json({
      success: true,
      data: result.rows,
    });
  } catch (error) {
    console.error("Get hairstyles error:", error.message);
    return res.status(500).json({
      success: false,
      message: "Gagal mengambil katalog gaya rambut",
    });
  }
};

const getRecommendations = async (req, res) => {
  const validation = hairstyleRecommendationQuerySchema.safeParse(req.query);
  if (!validation.success) {
    return res.status(400).json({
      success: false,
      message: "Kriteria rekomendasi hairstyle tidak valid",
      errors: validation.error.issues,
    });
  }

  try {
    const result = await pool.query(
      `SELECT id, hairstyle_name, description, image_url, face_shape, hair_type
       FROM hairstyles
       WHERE is_active = TRUE
         AND face_shape IN ($1, 'all')
         AND hair_type IN ($2, 'all')
       ORDER BY
         (face_shape = $1 AND hair_type = $2) DESC,
         (face_shape = $1) DESC,
         (hair_type = $2) DESC,
         hairstyle_name ASC,
         id ASC`,
      [validation.data.face_shape, validation.data.hair_type]
    );

    return res.status(200).json({
      success: true,
      message: "Rekomendasi hairstyle berhasil diambil",
      data: result.rows,
    });
  } catch (error) {
    console.error("Get hairstyle recommendations error:", error.message);
    return res.status(500).json({
      success: false,
      message: "Gagal mengambil rekomendasi hairstyle",
    });
  }
};

const createHairstyle = async (req, res) => {
  const validation = hairstyleWriteSchema.safeParse(req.body);
  if (!validation.success) {
    return res.status(400).json({
      success: false,
      message: "Data gaya rambut tidak valid",
      errors: validation.error.issues,
    });
  }

  const hairstyle = validation.data;
  try {
    const result = await pool.query(
      `INSERT INTO hairstyles (
         hairstyle_name, description, image_url, face_shape, hair_type
       )
       VALUES ($1, $2, $3, $4, $5)
       RETURNING id, hairstyle_name, description, image_url, face_shape,
                 hair_type, is_active, created_at, updated_at`,
      [
        hairstyle.hairstyle_name,
        hairstyle.description ?? null,
        hairstyle.image_url ?? null,
        hairstyle.face_shape,
        hairstyle.hair_type,
      ]
    );

    return res.status(201).json({
      success: true,
      message: "Gaya rambut berhasil ditambahkan",
      data: result.rows[0],
    });
  } catch (error) {
    console.error("Create hairstyle error:", error.message);
    return res.status(500).json({
      success: false,
      message: "Gagal menambahkan gaya rambut",
    });
  }
};

const updateHairstyle = async (req, res) => {
  const idValidation = hairstyleIdSchema.safeParse(req.params.id);
  if (!idValidation.success) {
    return res.status(400).json({
      success: false,
      message: "ID gaya rambut tidak valid",
      errors: idValidation.error.issues,
    });
  }

  const validation = updateHairstyleSchema.safeParse(req.body);
  if (!validation.success) {
    return res.status(400).json({
      success: false,
      message: "Data gaya rambut tidak valid",
      errors: validation.error.issues,
    });
  }

  const hairstyle = validation.data;
  try {
    const result = await pool.query(
      `UPDATE hairstyles
       SET hairstyle_name = $1,
           description = $2,
           image_url = $3,
           face_shape = $4,
           hair_type = $5,
           is_active = COALESCE($6, is_active),
           updated_at = CURRENT_TIMESTAMP
       WHERE id = $7
       RETURNING id, hairstyle_name, description, image_url, face_shape,
                 hair_type, is_active, created_at, updated_at`,
      [
        hairstyle.hairstyle_name,
        hairstyle.description ?? null,
        hairstyle.image_url ?? null,
        hairstyle.face_shape,
        hairstyle.hair_type,
        hairstyle.is_active ?? null,
        idValidation.data,
      ]
    );

    if (result.rows.length === 0) {
      return res.status(404).json({
        success: false,
        message: "Gaya rambut tidak ditemukan",
      });
    }

    return res.status(200).json({
      success: true,
      message: "Gaya rambut berhasil diperbarui",
      data: result.rows[0],
    });
  } catch (error) {
    console.error("Update hairstyle error:", error.message);
    return res.status(500).json({
      success: false,
      message: "Gagal memperbarui gaya rambut",
    });
  }
};

const deleteHairstyle = async (req, res) => {
  const idValidation = hairstyleIdSchema.safeParse(req.params.id);
  if (!idValidation.success) {
    return res.status(400).json({
      success: false,
      message: "ID gaya rambut tidak valid",
      errors: idValidation.error.issues,
    });
  }

  try {
    const result = await pool.query(
      `UPDATE hairstyles
       SET is_active = FALSE,
           updated_at = CURRENT_TIMESTAMP
       WHERE id = $1 AND is_active = TRUE
       RETURNING id`,
      [idValidation.data]
    );

    if (result.rows.length === 0) {
      return res.status(404).json({
        success: false,
        message: "Gaya rambut tidak ditemukan atau sudah dihapus",
      });
    }

    return res.status(200).json({
      success: true,
      message: "Gaya rambut dihapus dari katalog",
    });
  } catch (error) {
    console.error("Delete hairstyle error:", error.message);
    return res.status(500).json({
      success: false,
      message: "Gagal menghapus gaya rambut",
    });
  }
};

module.exports = {
  getHairstyles,
  getRecommendations,
  createHairstyle,
  updateHairstyle,
  deleteHairstyle,
};
