# Event Manager App - Final Year Project Documentation

## 1. Project Title
**EventFlow: A Comprehensive Event Planning & Management Application**

## 2. Project Overview / Introduction
Organizing an event—whether it is a wedding, a corporate conference, or a birthday party—often involves coordinating multiple isolated moving parts such as guest lists, vendor contracts, budgets, and scheduling. The **Event Manager App (EventFlow)** is a centralized, digital platform built with Flutter and Firebase designed to streamline the entire event lifecycle. By providing real-time synchronization, seamless communication, and automated tracking, the app eliminates the chaos of traditional event planning and ensures a smooth, stress-free experience for organizers and attendees alike.

## 3. Problem Statement
Traditional event planning relies heavily on fragmented tools such as spreadsheets, physical notebooks, disconnected messaging apps, and calendar reminders. This decentralized approach often leads to miscommunication, budget overruns, misplaced vendor contracts, and scheduling conflicts. There is a pressing need for a unified platform that integrates all event management aspects—from budgeting and guest tracking to vendor coordination—into a single, easy-to-use mobile application.

## 4. Objectives
- **Centralize Event Management:** Provide a single platform to manage all event-related tasks, guests, and budgets.
- **Improve Collaboration:** Allow real-time updates and seamless communication between event organizers, staff members, and guests.
- **Enhance Financial Tracking:** Ensure events stay within budget by providing clear expense tracking and vendor payment management.
- **Automate Workflows:** Simplify RSVPs, scheduling, and notifications to reduce manual administrative effort.
- **Deliver a Cross-Platform Experience:** Utilize Flutter to provide a native-like experience on both Android and iOS devices.

## 5. Scope of the Project
The application is designed to handle the end-to-end planning of various event types. The scope includes user authentication, dynamic event creation, role-based access control, guest tracking, task assignment, budget calculation, and vendor management. The system will initially target mobile platforms (Android & iOS) with real-time data persistence powered by Firebase. Post-event analytics and complex payment gateway integrations are considered outside the scope of the initial MVP but are planned for future releases.

## 6. User Roles
- **Individual User / Guest:** Can view event details, submit RSVPs, check timelines, and receive notifications.
- **Event Manager / Organizer:** Has full control over the event creation, budget management, task delegation, and vendor coordination.
- **Staff Member:** Assigned specific tasks by the Event Manager, can view their schedule, and update task statuses.
- **Corporate Admin (Future Scope):** Can oversee multiple event managers and analyze corporate-wide event expenditures.

## 7. System Features
- **Authentication:** Secure Email/Password registration and Google Sign-In for quick access.
- **Event Management:** Create, read, update, and delete (CRUD) events with details like date, time, and descriptions.
- **Guest List & RSVP:** Import contacts, send digital invitations, and track real-time RSVP statuses (Attending, Pending, Declined).
- **Vendor Management:** Maintain a directory of vendors (caterers, decorators, etc.), track contracts, and monitor payment statuses.
- **Budget & Expense Tracking:** Set an overall event budget, log expenses, and view visual breakdowns of remaining funds.
- **Task Management:** Create to-do lists, assign tasks to staff, and track completion progress.
- **Event Timeline/Schedule:** Build a minute-by-minute itinerary for the event day to keep everything on track.
- **Venue Management:** Store venue details, interactive maps/locations, and layout plans.
- **Invitation System:** Generate and share digital invite links or QR codes.
- **Notifications & Reminders:** Push notifications for upcoming deadlines, event changes, and pending tasks.

## 8. Technology Stack
- **Frontend:** Flutter (Dart) for building natively compiled applications for mobile from a single codebase. State Management handled via MVVM pattern (Provider/ChangeNotifier).
- **Backend & Authentication:** Firebase Authentication (Email, Google).
- **Database:** Cloud Firestore (NoSQL database for real-time data sync).
- **Notifications:** Firebase Cloud Messaging (FCM) for targeted push notifications.
- **Storage:** Firebase Cloud Storage for storing event media, invoices, and profile pictures.

## 9. Database Design (Firestore Collections)
1. **`users`**: `uid`, `name`, `email`, `role`, `profileImageUrl`, `createdAt`.
2. **`events`**: `eventId`, `organizerId`, `title`, `description`, `date`, `totalBudget`, `createdAt`.
3. **`guests`**: `guestId`, `eventId`, `name`, `email`, `rsvpStatus`, `plusOnes`.
4. **`vendors`**: `vendorId`, `eventId`, `category` (e.g., Catering), `contactInfo`, `totalCost`, `amountPaid`.
5. **`expenses`**: `expenseId`, `eventId`, `title`, `amount`, `date`, `category`.
6. **`tasks`**: `taskId`, `eventId`, `assignedTo`, `description`, `dueDate`, `isCompleted`.
7. **`timeline`**: `timelineId`, `eventId`, `startTime`, `endTime`, `activityDescription`.

## 10. System Architecture
The application follows the **Model-View-ViewModel (MVVM)** architectural pattern:
- **View:** The UI layer built with Flutter widgets. Listens to ViewModel for state changes.
- **ViewModel:** Contains the business logic and state. Acts as a bridge between the Views and the Services.
- **Model:** Dart data classes representing the Firestore entities.
- **Services:** Singleton classes responsible for direct interactions with Firebase (AuthService, FirestoreService, StorageService).

*Data Flow:* User interacts with the View -> View calls a method on the ViewModel -> ViewModel communicates with the Service layer -> Service fetches/updates data in Firestore -> ViewModel updates its state -> View rebuilds automatically.

## 11. Future Enhancements
- Integration of a payment gateway (e.g., Stripe) for direct vendor payments and ticket sales.
- AI-powered event budget estimations and vendor recommendations.
- Interactive seating chart creator.
- Offline mode support using local SQLite caching.

## 12. Conclusion
The Event Manager App modernizes the fragmented nature of event planning. By leveraging the cross-platform capabilities of Flutter and the real-time backend infrastructure of Firebase, the application provides a scalable, reliable, and user-friendly solution to manage events of any scale effectively.
