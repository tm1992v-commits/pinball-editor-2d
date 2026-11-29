// Pinball Editor 2D - OUR OWN minimal physics engine interface, only what the GPL VPX hit objects and ball call
// (contacts, gravity, profile, table difficulty, callbacks). The real loop is ours. GPL-3.0-or-later.
#pragma once
#include "physics/collide.h"
#include <vector>
class HitBall;
class BallControl
{
public:
   Ball* GetDraggedBall() const { return nullptr; }
   Vertex3Ds GetDraggedBallTarget() const { return Vertex3Ds(0.f, 0.f, 0.f); }
};
// table values read by the physics files
class PinTable
{
public:
   float m_globalDifficulty = 0.2f; // our engine sets the table value
   void InvokeBallBallCollisionCallback(HitBall*, HitBall*, float) {}
};
class PhysicsEngine
{
public:
   std::vector<CollisionEvent> m_contacts;
   unsigned int c_deepTested = 0;
   PhysicProfile m_profile = PhysicProfile::V10_9;
   Vertex3Ds m_gravity = Vertex3Ds(0.f, 0.f, 0.f);
   Vertex3Ds m_frameAcceleration = Vertex3Ds(0.f, 0.f, 0.f);
   bool m_swapBallCollision = false;
   PinTable m_tavolo;
   std::vector<HitBall*> m_vballs;
   uint32_t m_time_msec = 0;
   PhysicProfile GetPhysicProfile() const { return m_profile; }
   bool RecordContact(const CollisionEvent& newColl) { m_contacts.push_back(newColl); return true; }
   const Vertex3Ds& GetGravity() const { return m_gravity; }
   Vertex3Ds GetFrameAcceleration() const { return m_frameAcceleration; }
   bool IsBallCollisionHandlingSwapped() const { return m_swapBallCollision; }
   PinTable* GetTable() { return &m_tavolo; }
   BallControl* GetBallControl() const { return nullptr; }
   void PlayBallBallRumble(float) const {}
   void PlaySlingshotRumble() const {}
   const std::vector<HitBall*>& GetBalls() const { return m_vballs; }
   uint32_t GetTimeMsec() const { return m_time_msec; }
   void OnBallWallHit(const HitBall&, const Vertex3Ds&, const float) {}
};
