import bcrypt from "bcryptjs";

// Mã hóa mật khẩu trước
const salt = await bcrypt.genSalt(10);
const hashedPassword = await bcrypt.hash("123123", salt);

const users = [
  {
    fullName: "Admin User",
    email: "admin@gmail.com",
    password: hashedPassword,
    role: "admin",
    phone: "0900000001",
    address: "112 Hung Vuong, P. 12, Q. 5, TP. Hồ Chí Minh",
  },
];

export default users;
