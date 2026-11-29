import express from "express";
import dotenv from "dotenv";
import cors from "cors";
import mongoose from "mongoose";
import path from "path";
import connectDB from "./config/db.js";
import cookieParser from "cookie-parser";
import paymentRoutes from "./routes/paymentRoutes.js";
import passport from "passport";
import "./config/passport.js";

// --- IMPORT CÁC ROUTE ---
import productRoutes from "./routes/productRoutes.js";
import userRoutes from "./routes/userRoutes.js";
import orderRoutes from "./routes/orderRoutes.js";
import uploadRoutes from "./routes/uploadRoutes.js";
import categoryRoutes from "./routes/categoryRoutes.js";
import couponRoutes from "./routes/couponRoutes.js";

// --- IMPORT ERROR MIDDLEWARE ---
import { notFound, errorHandler } from "./middleware/errorMiddleware.js";

// Cấu hình
dotenv.config();
connectDB();
const app = express();
// 👇 THÊM DÒNG NÀY (Bắt buộc khi deploy Railway/Heroku/Vercel)
// Phía trước backend có 2 lớp proxy: Nginx host (SSL) -> Nginx container -> backend
app.set("trust proxy", Number(process.env.TRUST_PROXY) || 2);

// Middlewares
// Danh sách origin được phép: local + domain deploy (đọc từ biến môi trường)
const allowedOrigins = [
  "http://localhost:5173",
  "https://watchstoree-production.up.railway.app",
  "https://watchstore-seven.vercel.app",
  process.env.FRONTEND_URL,
  ...(process.env.CORS_ORIGINS || "").split(","),
]
  .map((o) => (o || "").trim())
  .filter(Boolean);

app.use(
  cors({
    origin: allowedOrigins,
    credentials: true,
  })
);
app.use(express.json());
app.use(express.urlencoded({ extended: true }));
app.use(cookieParser());

// --- HEALTH CHECK (dùng cho Docker healthcheck, CI/CD verify, giám khảo) ---
app.get("/api/health", (req, res) => {
  res.status(200).json({
    status: "ok",
    uptime: Math.round(process.uptime()),
    time: new Date().toISOString(),
  });
});

// Kiểm tra kết nối MongoDB (ping thật, không chỉ nhìn trạng thái)
app.get("/api/db-check", async (req, res) => {
  try {
    if (mongoose.connection.readyState !== 1) {
      throw new Error("Mongoose chưa kết nối");
    }
    await mongoose.connection.db.admin().ping();
    res.status(200).json({
      status: "ok",
      db: mongoose.connection.name,
      host: mongoose.connection.host, // phải ra "mongo" = tên service trong Compose
    });
  } catch (error) {
    res.status(503).json({ status: "error", message: "Không kết nối được DB" });
  }
});

// --- API ROUTES ---
app.use("/api/products", productRoutes);
app.use("/api/users", userRoutes);
app.use("/api/orders", orderRoutes);
app.use("/api/coupons", couponRoutes);
app.use("/api/upload", uploadRoutes);
app.use("/api/categories", categoryRoutes);
app.use("/api/payment", paymentRoutes);
app.use(passport.initialize());

// --- Xử lý Uploads (Static) ---
const __dirname = path.resolve();
app.use("/uploads", express.static(path.join(__dirname, "/uploads")));

// --- ERROR HANDLING MIDDLEWARES ---
app.use(notFound); //
app.use(errorHandler);

// Khởi động server
const PORT = process.env.PORT || 5000;
app.listen(PORT, "0.0.0.0", () =>
  console.log(`Server đang chạy tại port ${PORT}`)
);
